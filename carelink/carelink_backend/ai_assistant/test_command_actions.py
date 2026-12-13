from datetime import time
from decimal import Decimal
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.core.management import call_command
from django.test import TestCase
from rest_framework.test import APIClient

from doctors.models import Doctor, DoctorSlot, Appointment
from labs.models import LabCartItem
from medicines.models import Medicine, MedicineCartItem
from .models import ChatMessage
from patients.authentication import issue_session
from .models import ChatSession


class CommandActionTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        call_command('seed_labs', verbosity=0)
        cls.patient = get_user_model().objects.create_user('voicepatient', password='SafePass123!')
        cls.other = get_user_model().objects.create_user('otherpatient', password='SafePass123!')
        cls.doc = Doctor.objects.create(full_name='Dr. Test Doctor', specialty='Cardiology', qualifications='MBBS', hospital='Clinic', experience_years=5, consultation_fee=Decimal('800'))
        cls.slot = DoctorSlot.objects.create(doctor=cls.doc, day_of_week='Monday', start_time=time(16), consultation_type='video')

    def setUp(self):
        self.client = APIClient()
        self.client.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(self.patient)['token'])
        self.session = None

    def ask(self, query):
        data = {'query': query}
        if self.session:
            data['session_id'] = self.session
        with patch('ai_assistant.views.generate_ai_response', side_effect=AssertionError('Deterministic action must not call Gemini')):
            result = self.client.post('/api/ai-chat/', data, format='json')
        self.assertEqual(result.status_code, 200, result.content)
        self.session = result.data['session_id']
        return result.data

    def test_cbc_components(self):
        for q in ('i want to test my platelet', 'platelet', 'platelet count', 'hemoglobin', 'WBC', 'RBC', 'প্লেটলেট', 'i want to test my platelet level'):
            with self.subTest(query=q):
                r = self.ask(q)
                self.assertEqual([t['code'] for t in r['actions']['lab_tests']], ['cbc'])
                self.assertNotIn('emergency_call', r['actions'])

    def test_lab_add_by_voice_and_confirmation(self):
        self.ask('platelet')
        result = self.ask('add')
        self.assertEqual(result['actions']['lab_stage'], 'center')
        result = self.ask('first')
        self.assertEqual(result['actions']['lab_stage'], 'slot')
        result = self.ask('first')
        self.assertEqual(result['actions']['lab_stage'], 'method')
        result = self.ask('visit center')
        self.assertEqual(result['actions']['lab_stage'], 'confirm')
        self.assertEqual(LabCartItem.objects.count(), 0)
        result = self.ask('confirm')
        self.assertEqual(result['actions']['cart_changed'], 'lab')
        self.assertEqual(LabCartItem.objects.filter(patient=self.patient).count(), 1)
        self.assertEqual(LabCartItem.objects.filter(patient=self.other).count(), 0)
        self.assertEqual(ChatSession.objects.get(pk=self.session).messages.filter(role='model').last().actions['receipt']['type'], 'lab')

    def test_lab_cancel_does_not_mutate(self):
        self.ask('CBC')
        self.ask('add')
        self.ask('first')
        self.ask('first')
        self.ask('visit center')
        self.ask('do not add')
        self.assertEqual(LabCartItem.objects.count(), 0)

    def test_voice_booking_saved_in_chat(self):
        self.ask(f'doctor id {self.doc.pk}')
        self.ask('Monday 4 pm video')
        result = self.ask('confirm')
        self.assertIn('appointment_data', result['actions']['receipt'])
        self.assertNotIn('book_now', result['actions'])
        self.assertEqual(Appointment.objects.filter(patient=self.patient, slot=self.slot, status='pending').count(), 1)

    def test_negative_booking_not_executed(self):
        self.ask(f'doctor id {self.doc.pk}')
        self.ask('Monday 4 pm video')
        self.ask("don't book it")
        self.assertEqual(Appointment.objects.count(), 0)

    def test_home_collection_can_be_selected_without_clicking(self):
        self.ask('CBC')
        self.ask('add')
        self.ask('first')
        self.ask('first')
        r = self.ask('home collection')
        self.assertEqual(r['actions']['lab_stage'], 'address')
        r = self.ask('House 10, Road 5, Dhaka')
        self.assertEqual(r['actions']['lab_stage'], 'confirm')
        self.ask('add')
        item = LabCartItem.objects.get(patient=self.patient)
        self.assertEqual(item.collection_method, 'home')
        self.assertEqual(item.address, 'House 10, Road 5, Dhaka')

    def test_prescription_medicine_confirmation(self):
        call_command('loaddata', 'catalogue_data', verbosity=0)
        med = Medicine.objects.filter(in_stock=True, price__gte=0).first()
        session = ChatSession.objects.create(user=self.patient, title='Prescription')
        self.session = str(session.pk)
        ChatMessage.objects.create(session=session, user=self.patient, role='model', text='Prescription', medicines=[{
            'medicine_id': med.pk, 'name': med.name, 'in_stock': True, 'cart_quantity': 2}])
        r = self.ask('add all medicines')
        self.assertTrue(r['actions']['medicine_review'])
        self.assertEqual(MedicineCartItem.objects.count(), 0)
        r = self.ask('confirm')
        self.assertEqual(r['actions']['cart_changed'], 'medicine')
        self.assertEqual(MedicineCartItem.objects.get(patient=self.patient, medicine=med).quantity, 2)
