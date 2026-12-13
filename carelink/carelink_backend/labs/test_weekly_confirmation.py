from datetime import datetime, time, timedelta
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from patients.authentication import issue_session
from .models import DiagnosticCenter, LabTest, LabOffering, LabWeeklySlot, LabSlot, LabCartItem
from .scheduling import DHAKA, next_occurrence


class WeeklyConfirmationTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.patient = get_user_model().objects.create_user('weekly-patient', password='TestPassword123!')
        test = LabTest.objects.create(code='weekly-cbc', name='Weekly CBC', category='Blood Tests', sample_type='Blood Sample')
        center = DiagnosticCenter.objects.create(code='weekly-center', name='Weekly Center', address='Dhaka')
        cls.offering = LabOffering.objects.create(test=test, center=center, fee=500)
        cls.weekly = LabWeeklySlot.objects.create(offering=cls.offering, day_of_week=1, start_time=time(16), capacity=2)

    def setUp(self):
        self.client = APIClient()
        self.client.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(self.patient)['token'])

    def test_read_does_not_create_or_expose_date(self):
        res = self.client.get(f'/api/labs/offerings/{self.offering.pk}/slots/?weekly_only=1')
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data, [{'weekly_slot_id': self.weekly.pk, 'day_of_week': 1, 'start_time': '16:00:00'}])
        self.assertFalse(LabSlot.objects.exists())

    def test_resolve_after_time_passes(self):
        occurrence = next_occurrence(1, time(16))
        before = occurrence - timedelta(minutes=1)
        after = occurrence + timedelta(minutes=1)
        expected = occurrence + timedelta(days=7)
        # Mock only the scheduling module clock; authentication keeps real time.
        with patch('labs.scheduling.timezone', wraps=timezone) as clock:
            clock.now.return_value = before
            self.client.get(f'/api/labs/offerings/{self.offering.pk}/slots/?weekly_only=1')
            clock.now.return_value = after
            res = self.client.post('/api/labs/cart/', {'weekly_slot_id': self.weekly.pk,
                'expected_day_of_week': 1, 'expected_start_time': '16:00:00', 'collection_method': 'center'}, format='json')
        self.assertEqual(res.status_code, 201, res.data)
        self.assertTrue(res.data[0]['just_added'])
        self.assertEqual(LabCartItem.objects.get(patient=self.patient).slot.starts_at, expected)
        self.assertEqual(res.data[0]['starts_at'], expected.isoformat())

    def test_changed_rule_is_rejected(self):
        self.weekly.start_time = time(17)
        self.weekly.save(update_fields=['start_time'])
        res = self.client.post('/api/labs/cart/', {'weekly_slot_id': self.weekly.pk,
            'expected_day_of_week': 1, 'expected_start_time': '16:00:00', 'collection_method': 'center'}, format='json')
        self.assertEqual(res.status_code, 409)
        self.assertFalse(LabCartItem.objects.exists())

    def test_next_occurrence_boundaries(self):
        before = datetime(2026, 12, 14, 15, 59, tzinfo=DHAKA)
        self.assertEqual(next_occurrence(1, time(16), before), datetime(2026, 12, 14, 16, tzinfo=DHAKA))
        self.assertEqual(next_occurrence(1, time(16), before + timedelta(minutes=1)), datetime(2026, 12, 21, 16, tzinfo=DHAKA))
