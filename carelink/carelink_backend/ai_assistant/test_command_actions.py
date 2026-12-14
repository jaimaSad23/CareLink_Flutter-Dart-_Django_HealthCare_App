from datetime import time
from decimal import Decimal
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.core.management import call_command
from django.test import TestCase
from rest_framework.test import APIClient

from doctors.models import Doctor, DoctorSlot, Appointment
from payments.models import Payment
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

    def test_lab_weekday_then_time_without_dates(self):
        self.ask('CBC')
        self.ask('add')
        result = self.ask('first')
        self.assertEqual(result['actions']['lab_stage'], 'slot')
        self.assertNotRegex(result['reply'], r'\d{4}-\d{2}-\d{2}')
        for option in result['actions']['lab_options']:
            self.assertNotRegex(option['label'], r'\d{4}-\d{2}-\d{2}')
            self.assertNotIn('starts_at', option)
        result = self.ask('Tuesday')
        self.assertEqual(result['actions']['lab_selected_day'], 2)
        result = self.ask('4 PM')
        self.assertEqual(result['actions']['lab_stage'], 'method')
        self.assertEqual(result['actions']['lab_selected']['day_of_week'], 'tuesday')
        result = self.ask('visit center')
        self.assertNotRegex(result['reply'], r'\d{4}-\d{2}-\d{2}')
        self.assertFalse(LabCartItem.objects.exists())
        result = self.ask('confirm')
        self.assertEqual(result['actions']['cart_changed'], 'lab')
        self.assertRegex(result['reply'], r'\d{4}-\d{2}-\d{2}')

    def test_lab_cancel_does_not_mutate(self):
        self.ask('CBC')
        self.ask('add')
        self.ask('first')
        self.ask('first')
        self.ask('visit center')
        self.ask('do not add')
        self.assertEqual(LabCartItem.objects.count(), 0)

    def start_doctor_checkout(self):
        self.ask(f'doctor id {self.doc.pk}')
        self.ask('Monday 4 pm video')
        result = self.ask('confirm')
        self.assertEqual(result['actions']['doctor_payment_stage'], 'method')
        self.assertFalse(Appointment.objects.exists())
        self.assertFalse(Payment.objects.exists())
        return result

    def test_voice_wallet_checkout_requires_confirmation(self):
        self.start_doctor_checkout()
        result = self.ask('bKash')
        self.assertEqual(result['actions']['doctor_payment_stage'], 'confirm')
        self.assertFalse(Appointment.objects.exists())
        self.assertFalse(Payment.objects.exists())
        result = self.ask('confirm payment')
        receipt = result['actions']['receipt']['appointment_data']
        self.assertEqual(receipt['payment_status'], 'checkout_recorded')
        self.assertEqual(receipt['payment_amount_collected'], '0.00')
        self.assertEqual(Appointment.objects.count(), 1)
        self.assertEqual(Payment.objects.count(), 1)

    def test_checkout_cancel_no_mutation(self):
        self.start_doctor_checkout()
        self.ask('card')
        result = self.ask('cancel')
        self.assertNotIn('doctor_payment_stage', result['actions'])
        self.assertFalse(Appointment.objects.exists())
        self.assertFalse(Payment.objects.exists())

    def test_checkout_pay_later_is_explicit(self):
        self.start_doctor_checkout()
        self.ask('pay later')
        result = self.ask('confirm payment')
        receipt = result['actions']['receipt']['appointment_data']
        self.assertEqual(receipt['payment_method'], 'pay_later')
        self.assertEqual(receipt['payment_status'], 'unpaid')

    def test_changed_fee_does_not_create_booking(self):
        self.start_doctor_checkout()
        self.ask('pay later')
        Doctor.objects.filter(pk=self.doc.pk).update(consultation_fee=Decimal('900'))
        result = self.ask('confirm payment')
        self.assertNotIn('receipt', result['actions'])
        self.assertFalse(Appointment.objects.exists())
        self.assertFalse(Payment.objects.exists())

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

    def test_popup_all_online_methods_and_replay(self):
        for method in ('bkash', 'nagad', 'rocket', 'card'):
            with self.subTest(method=method):
                self.session = None
                prompt = self.start_doctor_checkout()['actions']
                command = f"checkout payment {prompt['checkout_id']} {method}"
                result = self.ask(command)
                receipt = result['actions']['receipt']['appointment_data']
                self.assertEqual(receipt['payment_status'], 'checkout_recorded')
                self.assertEqual(receipt['payment_amount_collected'], '0.00')
                self.assertEqual(receipt['payment_method'], 'card' if method == 'card' else 'wallet')
                self.assertEqual(receipt['wallet_provider'], '' if method == 'card' else method)
                replay = self.ask(command)
                self.assertEqual(replay['actions']['receipt']['appointment_data']['appointment_id'], receipt['appointment_id'])
                self.assertEqual(Appointment.objects.count(), 1)
                self.assertEqual(Payment.objects.count(), 1)
                Payment.objects.all().delete()
                Appointment.objects.all().delete()

    def test_popup_explicit_pay_later_and_replay(self):
        prompt = self.start_doctor_checkout()['actions']
        command = f"checkout payment {prompt['checkout_id']} pay_later"
        result = self.ask(command)
        receipt = result['actions']['receipt']['appointment_data']
        self.assertEqual(receipt['payment_status'], 'unpaid')
        replay = self.ask(command)
        self.assertEqual(replay['actions']['receipt']['appointment_data']['appointment_id'], receipt['appointment_id'])
        self.assertEqual(Appointment.objects.count(), 1)
        self.assertEqual(Payment.objects.count(), 1)

    def test_popup_stale_reference(self):
        from uuid import uuid4
        self.start_doctor_checkout()
        result = self.ask(f'checkout payment {uuid4()} bkash')
        self.assertTrue(result['actions']['checkout_error'])
        self.assertFalse(Appointment.objects.exists())
        self.assertFalse(Payment.objects.exists())

    def test_regular_doctor_api_records_checkout_and_rejects_fake_payment(self):
        from uuid import uuid4
        data = {'slot': self.slot.pk, 'checkout_id': str(uuid4()),
                'payment_method': 'wallet', 'wallet_provider': 'bkash',
                'expected_amount': '800.00'}
        response = self.client.post('/api/appointments/confirm/',
                                    {**data, 'test_payment': True}, format='json')
        self.assertEqual(response.status_code, 400)
        self.assertFalse(Appointment.objects.exists())
        self.assertFalse(Payment.objects.exists())
        response = self.client.post('/api/appointments/confirm/', data, format='json')
        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.data['payment_status'], 'checkout_recorded')
        self.assertEqual(response.data['payment_amount_collected'], '0.00')
        self.assertEqual(self.client.post('/api/appointments/confirm/', data, format='json').status_code, 200)
        self.assertEqual(Appointment.objects.count(), 1)
        self.assertEqual(Payment.objects.count(), 1)
