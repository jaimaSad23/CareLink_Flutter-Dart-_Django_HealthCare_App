import uuid
from datetime import time, timedelta
from decimal import Decimal

from django.contrib.auth import get_user_model
from django.core.cache import cache
from django.core.management import call_command
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from doctors.models import Appointment, Doctor, DoctorSlot
from labs.models import LabBooking, LabOffering, LabSlot
from medication.models import Prescription


class PortalReplyTests(TestCase):
    def setUp(self):
        cache.clear()
        call_command('seed_labs', verbosity=0)
        User = get_user_model()
        self.patient = User.objects.create_user('pat', password='Str0ng!Passw0rd', first_name='Pat')
        User.objects.create_superuser('root', 'root@example.com', 'R00t!Passw0rd')
        self.doctor = Doctor.objects.create(full_name='Dr. A', specialty='Medicine', qualifications='MBBS',
                                            hospital='X', consultation_fee=Decimal('500'))
        self.slot = DoctorSlot.objects.create(doctor=self.doctor, day_of_week='Saturday', start_time=time(9),
                                              consultation_type='video')
        self.appt = Appointment.objects.create(patient=self.patient, doctor=self.doctor, slot=self.slot,
                                               patient_card={'day_of_week': 'Saturday'})
        offering = LabOffering.objects.first()
        lab_slot = LabSlot.objects.create(offering=offering, starts_at=timezone.now() + timedelta(days=1))
        self.booking = LabBooking.objects.create(patient=self.patient, slot=lab_slot, collection_method='center',
                                                 fee=Decimal('500'))
        self.admin = APIClient()
        token = self.admin.post('/api/auth/login/', {'username': 'root', 'password': 'R00t!Passw0rd'},
                                format='json').data['token']
        self.admin.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')
        self.pat = APIClient()
        token = self.pat.post('/api/auth/login/', {'username': 'pat', 'password': 'Str0ng!Passw0rd'},
                              format='json').data['token']
        self.pat.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')

    def notifications(self):
        return self.pat.get('/api/patient/notifications/').data['notifications']

    def test_portal_page_is_served(self):
        response = self.client.get('/portal/')
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'CareLink Admin')

    def test_confirm_with_message_and_link_reaches_patient(self):
        r = self.admin.patch(f'/api/admin/appointments/{self.appt.pk}/', {
            'status': 'confirmed', 'message': 'See you Saturday.', 'meeting_link': 'https://meet.example.com/abc'},
            format='json')
        self.assertEqual(r.status_code, 200, r.content)
        self.assertEqual(r.data['updates'][0]['message'], 'See you Saturday.')
        events = self.notifications()
        reply = next(e for e in events if e['id'].startswith('reply:'))
        self.assertIn('See you Saturday.', reply['message'])
        self.assertEqual(reply['meeting_link'], 'https://meet.example.com/abc')
        self.assertTrue(any('Saturday 09:00 AM' in e['message'] for e in events), events)
        history = self.pat.get('/api/patient/profile/appointments/').data['results'][0]
        self.assertEqual(history['admin_message'], 'See you Saturday.')
        self.assertEqual(history['day_of_week'], 'Saturday')

    def test_message_only_and_validation(self):
        r = self.admin.patch(f'/api/admin/appointments/{self.appt.pk}/', {}, format='json')
        self.assertEqual(r.status_code, 400)
        r = self.admin.patch(f'/api/admin/appointments/{self.appt.pk}/', {'meeting_link': 'javascript:alert(1)'},
                             format='json')
        self.assertEqual(r.status_code, 400)
        r = self.admin.patch(f'/api/admin/appointments/{self.appt.pk}/', {'message': 'Please bring old reports.'},
                             format='json')
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data['status'], 'pending')

    def test_lab_report_upload_completes_booking(self):
        self.admin.patch(f'/api/admin/lab-bookings/{self.booking.pk}/', {'status': 'confirmed'}, format='json')
        bad = self.admin.post(f'/api/admin/lab-bookings/{self.booking.pk}/report/',
                              {'pdf': SimpleUploadedFile('r.pdf', b'hello')}, format='multipart')
        self.assertEqual(bad.status_code, 400)
        pdf = SimpleUploadedFile('result.pdf', b'%PDF-1.4 test', content_type='application/pdf')
        r = self.admin.post(f'/api/admin/lab-bookings/{self.booking.pk}/report/',
                            {'pdf': pdf, 'summary': 'All values normal.'}, format='multipart')
        self.assertEqual(r.status_code, 200, r.content)
        self.assertEqual(r.data['status'], 'completed')
        self.assertTrue(r.data['has_report'])
        self.assertTrue(any(e['title'] == 'Lab report available' for e in self.notifications()))
        report = self.pat.get(f'/api/labs/bookings/{self.booking.pk}/report/')
        self.assertEqual(report.data['summary'], 'All values normal.')
        bookings = self.pat.get('/api/labs/bookings/').data
        self.assertIn('ready', bookings[0]['admin_message'])

    def test_prescription_note(self):
        p = Prescription.objects.create(patient=self.patient, original_filename='prescription.jpg',
                                        file_size_bytes=10, status='analyzed',
                                        extracted_data={'medicines': [{'extracted': {'name': 'Napa'},
                                                                       'verification': {'status': 'matched'},
                                                                       'needs_review': False}]})
        rows = self.admin.get('/api/admin/prescriptions/').data['results']
        self.assertEqual(rows[0]['extracted'][0]['name'], 'Napa')
        r = self.admin.patch(f'/api/admin/prescriptions/{p.pk}/', {'message': 'Dose confirmed.'}, format='json')
        self.assertEqual(r.status_code, 200, r.content)
        self.assertTrue(any('Dose confirmed.' in e['message'] for e in self.notifications()))

    def test_weekly_doctor_slots(self):
        r = self.admin.post(f'/api/admin/doctors/{self.doctor.pk}/slots/', {
            'day_of_week': 'Monday', 'start_time': '10:30', 'consultation_type': 'physical'}, format='json')
        self.assertEqual(r.status_code, 201, r.content)
        days = [row['day_of_week'] for row in r.data['results']]
        self.assertEqual(days, ['Monday', 'Saturday'])
        self.assertTrue(r.data['results'][1]['booked'])
        bad = self.admin.post(f'/api/admin/doctors/{self.doctor.pk}/slots/', {
            'day_of_week': '2026-12-14', 'start_time': '10:30', 'consultation_type': 'physical'}, format='json')
        self.assertEqual(bad.status_code, 400)
        new_id = r.data['results'][0]['id']
        self.assertEqual(self.admin.delete(f'/api/admin/doctor-slots/{new_id}/').status_code, 200)
        self.assertEqual(self.admin.delete(f'/api/admin/doctor-slots/{self.slot.pk}/').status_code, 400)

    def test_patient_cannot_use_admin_api(self):
        self.assertIn(self.pat.get('/api/admin/prescriptions/').status_code, (401, 403))
