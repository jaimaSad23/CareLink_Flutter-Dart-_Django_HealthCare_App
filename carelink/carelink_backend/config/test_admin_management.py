from datetime import time
from django.contrib.auth import get_user_model
from django.contrib.auth.models import Permission
from django.core.cache import cache
from django.test import TestCase
from rest_framework.test import APIClient
from doctors.models import Doctor, DoctorSlot, Appointment
from labs.models import LabTest, LabOffering, LabWeeklySlot
from medicines.models import Category, Medicine
from medication.models import MedicalDocument
from ai_assistant.models import ChatSession
from patients.authentication import issue_session


class ManagementTests(TestCase):
    base = '/api/admin/manage/'

    def setUp(self):
        cache.clear()
        User = get_user_model()
        self.root = User.objects.create_superuser('manager', 'manager@example.com', 'StrongPass1!')
        self.patient = User.objects.create_user('patient', password='StrongPass1!')
        self.api = APIClient()
        self.api.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(self.root)['token'])

    def add(self, key, data):
        r = self.api.post(self.base + key + '/', data, format='json')
        self.assertEqual(r.status_code, 201, r.data)
        return r.data['id']

    def delete(self, key, pk, expected=204):
        r = self.api.delete(f'{self.base}{key}/{pk}/?confirm={pk}')
        self.assertEqual(r.status_code, expected, getattr(r, 'data', None))

    def test_doctor_and_slot_crud(self):
        fields = self.api.get(self.base + 'doctors/schema/').data['fields']
        self.assertTrue(next(f for f in fields if f['name']=='full_name')['required'])
        doctor = self.add('doctors', {'full_name':'New Doctor','specialty':'Medicine','qualifications':'MBBS',
                                      'hospital':'Hospital','consultation_fee':'500.00'})
        slot = self.add('doctor-slots', {'doctor':doctor,'day_of_week':'Monday','start_time':'09:30','consultation_type':'video'})
        r = self.api.patch(f'{self.base}doctors/{doctor}/', {'full_name':'Edited Doctor','consultation_fee':'650'}, format='json')
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(Doctor.objects.get(pk=doctor).full_name,'Edited Doctor')
        self.assertEqual(self.api.patch(f'{self.base}doctors/{doctor}/', {'rating':'9.0'}, format='json').status_code,400)
        self.assertEqual(self.api.delete(f'{self.base}doctors/{doctor}/').status_code,400)
        self.delete('doctor-slots',slot)
        self.delete('doctors',doctor)
        self.assertFalse(Doctor.objects.filter(pk=doctor).exists())

    def test_medicine_and_category(self):
        category = self.add('medicine-categories', {'name':'New category'})
        med = self.add('medicines', {'name':'New medicine','generic_name':'Generic','category':category,
            'price':'10','dosage_form':'Tablet','manufacturer':'Maker','requires_prescription':True})
        self.assertTrue(Medicine.objects.get(pk=med).requires_prescription)
        self.assertEqual(self.api.patch(f'{self.base}medicines/{med}/',{'price':'-1'},format='json').status_code,400)
        self.delete('medicine-categories',category,400)
        self.delete('medicines',med)
        self.delete('medicine-categories',category)

    def test_lab_test_center_offering_weekday(self):
        lab = self.add('lab-tests',{'code':'new-test','name':'New test','category':'Blood','sample_type':'Blood'})
        center = self.add('diagnostic-centers',{'code':'new-center','name':'New center','address':'Dhaka','is_sample':False})
        offer = self.add('lab-offerings',{'test':lab,'center':center,'fee':'500'})
        slot = self.add('lab-weekly-slots',{'offering':offer,'day_of_week':1,'start_time':'10:00','capacity':2})
        self.assertEqual(LabWeeklySlot.objects.get(pk=slot).day_of_week,1)
        self.assertEqual(self.api.patch(f'{self.base}lab-weekly-slots/{slot}/',{'capacity':0},format='json').status_code,400)
        self.delete('lab-tests',lab,400)
        self.delete('lab-weekly-slots',slot)
        self.delete('lab-offerings',offer)
        self.delete('lab-tests',lab)
        self.delete('diagnostic-centers',center)

    def test_patient_delete_and_protected_history(self):
        pk = self.patient.pk
        ChatSession.objects.create(user=self.patient)
        doc = MedicalDocument.objects.create(patient=self.patient,kind='lab_report',filename='r.png',mime_type='image/png',content=b'123',size_bytes=3)
        self.delete('patient-documents',doc.pk)
        self.assertFalse(MedicalDocument.objects.filter(pk=doc.pk).exists())
        self.delete('patients',self.root.pk,404)
        doctor = Doctor.objects.create(full_name='D',specialty='S',qualifications='Q',hospital='H',consultation_fee=10)
        slot = DoctorSlot.objects.create(doctor=doctor,day_of_week='Monday',start_time=time(9),consultation_type='video')
        appointment = Appointment.objects.create(patient=self.patient,doctor=doctor,slot=slot)
        self.delete('patients',pk,400)
        self.delete('doctors',doctor.pk,400)
        self.assertEqual(self.api.patch(f'{self.base}patients/{pk}/',{'is_active':False},format='json').status_code,200)
        appointment.delete()
        self.delete('patients',pk)
        self.assertFalse(get_user_model().objects.filter(pk=pk).exists())
        self.assertFalse(ChatSession.objects.filter(user_id=pk).exists())

    def test_permissions(self):
        pat = APIClient()
        pat.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(self.patient)['token'])
        self.assertIn(pat.get(self.base).status_code,(401,403))
        staff = get_user_model().objects.create_user('staff',password='StrongPass1!',is_staff=True)
        staff.user_permissions.add(Permission.objects.get(content_type__app_label='doctors',codename='view_doctor'))
        client = APIClient()
        client.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(staff)['token'])
        self.assertEqual(client.get(self.base+'doctors/').status_code,200)
        self.assertEqual(client.post(self.base+'doctors/',{},format='json').status_code,403)
        self.assertEqual(client.get(self.base+'patients/').status_code,403)
