from decimal import Decimal

from django.contrib.auth import get_user_model
from django.core.cache import cache
from django.db import connection
from django.test import TestCase
from django.test.utils import CaptureQueriesContext
from rest_framework.test import APIClient

from doctors.models import Doctor
from patients.authentication import issue_session
from patients.models import AccountSession


class FastCacheTests(TestCase):
    def setUp(self):
        cache.clear()
        self.client = APIClient(SERVER_NAME='127.0.0.1')

    def test_catalogue_served_from_cache_and_refreshed_after_edit(self):
        doctor = Doctor.objects.create(full_name='Dr. A', specialty='Medicine', qualifications='MBBS',
                                       hospital='H', consultation_fee=Decimal('500'))
        self.assertEqual(self.client.get('/api/doctors/').json()[0]['full_name'], 'Dr. A')
        with CaptureQueriesContext(connection) as queries:
            self.assertEqual(self.client.get('/api/doctors/').status_code, 200)
        self.assertEqual(len(queries), 0)
        doctor.full_name = 'Dr. B'
        doctor.save()
        self.assertEqual(self.client.get('/api/doctors/').json()[0]['full_name'], 'Dr. B')

    def test_token_cached_but_logout_revokes_at_once(self):
        user = get_user_model().objects.create_user('pat', password='Str0ng!Passw0rd')
        self.client.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(user)['token'])
        self.assertEqual(self.client.get('/api/auth/me/').status_code, 200)
        with CaptureQueriesContext(connection) as queries:
            self.assertEqual(self.client.get('/api/auth/me/').status_code, 200)
        self.assertFalse(any('account_session' in q['sql'].lower() for q in queries.captured_queries))
        self.assertEqual(self.client.post('/api/auth/logout/', {}, format='json').status_code, 204)
        self.assertFalse(AccountSession.objects.filter(user=user).exists())
        self.assertEqual(self.client.get('/api/auth/me/').status_code, 401)

    def test_password_change_revokes_cached_token(self):
        user = get_user_model().objects.create_user('pat2', password='Str0ng!Passw0rd')
        self.client.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(user)['token'])
        self.assertEqual(self.client.get('/api/auth/me/').status_code, 200)
        user.set_password('An0ther!Passw0rd')
        user.save()
        self.assertEqual(self.client.get('/api/auth/me/').status_code, 401)


class EventCacheTests(TestCase):
    def test_notifications_refresh_after_new_order(self):
        cache.clear()
        from medicines.cart_models import MedicineOrder
        from payments.models import Payment
        import uuid
        user = get_user_model().objects.create_user('pat3', password='Str0ng!Passw0rd')
        client = APIClient(SERVER_NAME='127.0.0.1')
        client.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(user)['token'])
        self.assertEqual(client.get('/api/patient/notifications/').json()['notifications'], [])
        with CaptureQueriesContext(connection) as queries:
            client.get('/api/patient/notifications/')
        self.assertLessEqual(len(queries), 1)  # only the read-state lookup
        pay = Payment.objects.create(checkout_id=uuid.uuid4(), patient=user, source='medicine', source_reference='1',
                                     amount=Decimal('10'), method='pay_later', status='unpaid')
        MedicineOrder.objects.create(patient=user, payment=pay, items=[], delivery_address='Dhaka',
                                     subtotal=Decimal('10'), delivery_fee=Decimal('0'), discount=Decimal('0'),
                                     total=Decimal('10'))
        data = client.get('/api/patient/notifications/').json()
        self.assertEqual(data['unread_count'], 1)
