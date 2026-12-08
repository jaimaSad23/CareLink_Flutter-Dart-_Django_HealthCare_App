from decimal import Decimal

from django.contrib.auth import get_user_model
from django.contrib.auth.models import Permission
from django.core.cache import cache
from django.test import TestCase
from rest_framework.test import APIClient

from doctors.models import Doctor
from patients.models import PatientHealthProfile


class LoginTests(TestCase):
    def setUp(self):
        cache.clear()  # login throttle
        self.client = APIClient()
        User = get_user_model()
        self.patient = User.objects.create_user('jaima', email='Jaima@Example.com', password='Str0ng!Passw0rd')
        self.admin = User.objects.create_user('boss', email='boss@example.com', password='Adm1n!Passw0rd',
                                              is_staff=True)
        self.superuser = User.objects.create_superuser('root', 'root@example.com', 'R00t!Passw0rd')

    def login(self, username, password):
        return self.client.post('/api/auth/login/', {'username': username, 'password': password}, format='json')

    def test_unified_login_endpoint_exists_and_returns_role(self):
        response = self.login('jaima', 'Str0ng!Passw0rd')
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(response.data['role'], 'patient')
        self.assertEqual(self.login('boss', 'Adm1n!Passw0rd').data['role'], 'admin')

    def test_username_is_case_insensitive_and_email_works(self):
        for name in ('JAIMA', ' Jaima ', 'jaima@example.com', 'JAIMA@EXAMPLE.COM'):
            with self.subTest(name=name):
                self.assertEqual(self.login(name, 'Str0ng!Passw0rd').status_code, 200)

    def test_wrong_password_is_rejected_with_message(self):
        response = self.login('jaima', 'wrong')
        self.assertIn(response.status_code, (401, 403))
        self.assertEqual(str(response.data['detail']), 'Invalid username or password.')

    def test_session_me_and_logout(self):
        token = self.login('jaima', 'Str0ng!Passw0rd').data['token']
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')
        self.assertEqual(self.client.get('/api/auth/me/').data['role'], 'patient')
        self.assertEqual(self.client.post('/api/auth/logout/').status_code, 204)
        self.assertEqual(self.client.get('/api/auth/me/').status_code, 401)

    def test_register_then_login_with_capitals(self):
        response = self.client.post('/api/auth/register/', {
            'full_name': '  New   Patient ', 'email': 'NEW@example.com', 'username': 'NewUser',
            'password': 'Str0ng!Passw0rd2', 'confirm_password': 'Str0ng!Passw0rd2', 'consent': True,
            'phone_number': '+8801711111111', 'date_of_birth': '1999-01-01', 'gender': 'Female',
            'height_cm': '160', 'weight_kg': '55', 'blood_group': 'A+'}, format='json')
        self.assertEqual(response.status_code, 201, response.content)
        self.assertEqual(self.login('NewUser', 'Str0ng!Passw0rd2').status_code, 200)
        duplicate = self.client.post('/api/auth/register/', {
            'full_name': 'Other', 'email': 'new@EXAMPLE.com', 'username': 'other1',
            'password': 'Str0ng!Passw0rd2', 'confirm_password': 'Str0ng!Passw0rd2', 'consent': True,
            'phone_number': '+8801711111111', 'date_of_birth': '1999-01-01', 'gender': 'Female',
            'height_cm': '160', 'weight_kg': '55', 'blood_group': 'A+'}, format='json')
        self.assertEqual(duplicate.status_code, 400)
        self.assertIn('email', duplicate.data)

    def test_recovery_accepts_any_capitalisation(self):
        PatientHealthProfile.objects.create(patient=self.patient, recovery_digest=__import__(
            'patients.authentication', fromlist=['digest']).digest('code-123'))
        response = self.client.post('/api/auth/recover/', {
            'username': 'Jaima', 'recovery_code': 'code-123',
            'password': 'N3w!Passw0rd', 'confirm_password': 'N3w!Passw0rd'}, format='json')
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(self.login('jaima', 'N3w!Passw0rd').status_code, 200)

    def test_admin_dashboard_requires_admin_and_permissions(self):
        patient_token = self.login('jaima', 'Str0ng!Passw0rd').data['token']
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {patient_token}')
        self.assertEqual(self.client.get('/api/admin/dashboard/').status_code, 403)

        Doctor.objects.create(full_name='Dr. A', specialty='Cardiologist', qualifications='MBBS',
                              hospital='X', consultation_fee=Decimal('500'))
        staff_token = self.login('boss', 'Adm1n!Passw0rd').data['token']
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {staff_token}')
        data = self.client.get('/api/admin/dashboard/').data
        self.assertNotIn('doctors_active', data['kpis'])
        self.assertEqual(self.client.get('/api/admin/doctors/').status_code, 403)
        self.admin.user_permissions.add(Permission.objects.get(codename='view_doctor'))
        self.assertEqual(self.client.get('/api/admin/doctors/').status_code, 200)
        self.assertEqual(self.client.patch('/api/admin/doctors/1/', {'is_active': False}, format='json').status_code, 403)

        root_token = self.login('root', 'R00t!Passw0rd').data['token']
        self.client.credentials(HTTP_AUTHORIZATION=f'Bearer {root_token}')
        data = self.client.get('/api/admin/dashboard/').data
        self.assertEqual(data['kpis']['doctors_active'], 1)
        self.assertEqual(len(data['trend']), 14)
        doctor_id = Doctor.objects.get().pk
        response = self.client.patch(f'/api/admin/doctors/{doctor_id}/', {'is_active': False}, format='json')
        self.assertFalse(response.data['is_active'])
        for path in ('appointments', 'lab-bookings', 'medicine-orders', 'medicines', 'patients'):
            self.assertEqual(self.client.get(f'/api/admin/{path}/').status_code, 200, path)


class AdminDataTests(TestCase):
    def test_dashboard_rows_and_status_changes(self):
        import uuid
        from datetime import time, timedelta
        from django.core.management import call_command
        from django.utils import timezone
        from doctors.models import Appointment, DoctorSlot
        from labs.models import LabBooking, LabOffering, LabSlot
        from medicines.cart_models import MedicineOrder
        from payments.models import Payment
        call_command('seed_labs', verbosity=0)
        User = get_user_model()
        patient = User.objects.create_user('pat', password='Str0ng!Passw0rd', first_name='Pat')
        User.objects.create_superuser('root', 'root@example.com', 'R00t!Passw0rd')
        doctor = Doctor.objects.create(full_name='Dr. A', specialty='Cardiologist', qualifications='MBBS',
                                       hospital='X', consultation_fee=Decimal('500'))
        slot = DoctorSlot.objects.create(doctor=doctor, day_of_week='Monday', start_time=time(9), consultation_type='video')
        appt = Appointment.objects.create(patient=patient, doctor=doctor, slot=slot,
                                          patient_card={'appointment_date': timezone.localdate().isoformat()})
        offering = LabOffering.objects.first()
        lab_slot = LabSlot.objects.create(offering=offering, starts_at=timezone.now() + timedelta(days=1))
        booking = LabBooking.objects.create(patient=patient, slot=lab_slot, collection_method='center', fee=Decimal('500'))
        payment = Payment.objects.create(checkout_id=uuid.uuid4(), patient=patient, source='medicine', source_reference='1',
                                         amount=Decimal('100'), method='pay_later', status='unpaid')
        order = MedicineOrder.objects.create(patient=patient, payment=payment, items=[{'name': 'Napa', 'quantity': 2}],
                                             delivery_address='Dhaka', subtotal=Decimal('90'), delivery_fee=Decimal('10'),
                                             discount=Decimal('0'), total=Decimal('100'))
        client = APIClient()
        token = client.post('/api/auth/login/', {'username': 'root', 'password': 'R00t!Passw0rd'}, format='json').data['token']
        client.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')
        data = client.get('/api/admin/dashboard/').data
        self.assertEqual(data['kpis']['appointments_pending'], 1)
        self.assertEqual(data['kpis']['appointments_today'], 1)
        self.assertEqual(data['kpis']['orders_open'], 1)
        self.assertEqual(data['trend'][-1]['appointments'], 1)
        self.assertEqual(len(data['recent']['lab_bookings']), 1)
        self.assertTrue(data['alerts'])
        r = client.patch(f'/api/admin/appointments/{appt.pk}/', {'status': 'completed'}, format='json')
        self.assertEqual(r.status_code, 400)
        r = client.patch(f'/api/admin/appointments/{appt.pk}/', {'status': 'confirmed'}, format='json')
        self.assertEqual(r.data['status'], 'confirmed')
        self.assertEqual(client.patch(f'/api/admin/lab-bookings/{booking.pk}/', {'status': 'confirmed'}, format='json').data['status'], 'confirmed')
        self.assertEqual(client.patch(f'/api/admin/medicine-orders/{order.pk}/', {'status': 'processing'}, format='json').data['next_statuses'], ['cancelled', 'dispatched'])
        self.assertEqual(client.get('/api/admin/patients/?q=pat').data['results'][0]['orders'], 1)
        # The patient sees the change as a notification.
        patient_client = APIClient()
        ptoken = patient_client.post('/api/auth/login/', {'username': 'pat', 'password': 'Str0ng!Passw0rd'}, format='json').data['token']
        patient_client.credentials(HTTP_AUTHORIZATION=f'Bearer {ptoken}')
        titles = [n['message'] for n in patient_client.get('/api/patient/notifications/').data['notifications']]
        self.assertTrue(any('Processing' in t for t in titles), titles)
