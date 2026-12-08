from datetime import time
from decimal import Decimal

from django.contrib.auth import get_user_model
from django.core.management import call_command
from django.test import TestCase
from rest_framework.test import APIClient

from doctors.models import Doctor, DoctorSlot
from patients.authentication import issue_session
from .conversation_actions import direct_reply
from .models import ChatMessage, ChatSession


class TypedLookupTests(TestCase):
    """Doctor, lab test and medicine requests typed into the assistant (no Gemini call)."""

    @classmethod
    def setUpTestData(cls):
        call_command('loaddata', 'catalogue_data', verbosity=0)
        call_command('seed_labs', verbosity=0)
        cls.jaima = Doctor.objects.create(full_name='Dr. Jaima Sadia', specialty='Cardiologist',
                                          qualifications='MBBS, FCPS', hospital='Square Hospital',
                                          experience_years=9, consultation_fee=Decimal('800'),
                                          rating=Decimal('4.8'), rating_count=120)
        cls.rahman = Doctor.objects.create(full_name='Dr. Mahbubur Rahman', specialty='Neurologist',
                                           qualifications='MBBS, MD', hospital='Labaid',
                                           experience_years=15, consultation_fee=Decimal('1000'))
        cls.rahim = Doctor.objects.create(full_name='Prof. Dr. Abdur Rahim', specialty='Neurologist',
                                          qualifications='MBBS', hospital='PG Hospital',
                                          experience_years=20, consultation_fee=Decimal('1200'))
        DoctorSlot.objects.create(doctor=cls.jaima, day_of_week='Monday', start_time=time(10),
                                  consultation_type='physical')

    def ask(self, text, previous=None):
        return direct_reply(text, None, previous)

    def test_book_appointment_with_named_doctor_shows_details_and_slots(self):
        for text in ('book appointment dr jaima', 'Dr Jaima', 'dr. jaima sadia',
                     'I want to book an appointment with doctor Jaima', 'appointment with jaima'):
            with self.subTest(text=text):
                result = self.ask(text)
                self.assertIsNotNone(result)
                self.assertEqual(result['actions']['doctor_profile'], self.jaima.pk)
                self.assertEqual(result['actions']['show_slots'], self.jaima.pk)
                self.assertIn('Square Hospital', result['reply'])

    def test_unknown_doctor_lists_closest_names(self):
        result = self.ask('dr jaimaa khan')
        self.assertIn('doctor_matches', result['actions'])
        self.assertEqual(result['actions']['doctor_matches'][0], self.jaima.pk)
        result = self.ask('book appointment with dr rahmin')
        self.assertIn(self.rahim.pk, result['actions']['doctor_matches'])

    def test_choosing_from_closest_names(self):
        first = self.ask('dr rahmon')
        message = ChatMessage(role='model', text=first['reply'], actions=first['actions'])
        ids = first['actions']['doctor_matches']
        chosen = self.ask('doctor id %d' % ids[0], message)
        self.assertEqual(chosen['actions']['doctor_profile'], ids[0])
        chosen = self.ask('1', message)
        self.assertEqual(chosen['actions']['doctor_profile'], ids[0])

    def test_doctor_without_slots_offers_specialty(self):
        result = self.ask('dr rahman')
        self.assertEqual(result['actions']['doctor_profile'], self.rahman.pk)
        self.assertEqual(result['actions']['offer_doctors'], 'Neurologist')

    def test_specialty_request_lists_doctors(self):
        result = self.ask('show neurologists')
        self.assertEqual(result['actions']['show_doctors'], 'Neurologist')

    def test_specialty_chip_message(self):
        result = self.ask('show Cardiologist doctors')
        self.assertEqual(result['actions']['show_doctors'], 'Cardiologist')

    def test_ai_answer_gets_test_card(self):
        from .conversation_actions import prepare_actions
        result = prepare_actions({'reply': 'A high WBC can mean infection.', 'intent': 'report',
                                  'doctor_recommendation': None, 'medicines': None, 'tests': []},
                                 None, 'what does high wbc in my cbc mean')
        self.assertEqual(result['actions']['lab_tests'][0]['code'], 'cbc')
        self.assertNotIn('intent', result)

    def test_generic_booking_asks_for_doctor(self):
        result = self.ask('I want to book a doctor appointment')
        self.assertIn('Cardiologist', result['actions']['specialties'])

    def test_lab_tests(self):
        for text, code in (('cbc', 'cbc'), ('I want to do a CBC test', 'cbc'), ('lipid profile price', 'lipid'),
                           ('book thyroid test', 'thyroid'), ('blood sugar test', 'glucose'), ('HbA1c', 'hba1c')):
            with self.subTest(text=text):
                result = self.ask(text)
                self.assertEqual(result['actions']['lab_tests'][0]['code'], code)
                self.assertIsNotNone(result['actions']['lab_tests'][0]['min_fee'])
                self.assertIn('Add to lab cart', result['reply'])

    def test_misspelled_test_suggests_closest(self):
        result = self.ask('lipd profle test')
        self.assertEqual(result['actions']['lab_tests'][0]['code'], 'lipid')

    def test_medicine_details_never_order(self):
        for text, name in (('napa', 'Napa 500 mg'), ('tell me about seclo 20', 'Seclo 20 mg'),
                           ('what is napa extend', 'Napa Extend 665 mg'), ('esomeprazole tablet', 'Nexium 20 mg')):
            with self.subTest(text=text):
                result = self.ask(text)
                names = [m['name'] for m in result['actions']['medicine_info']]
                self.assertIn(name, names)
                self.assertTrue(result['actions']['prescription_required'])
                self.assertIn('without a valid prescription', result['reply'])
                self.assertNotIn('tests', result['actions'])

    def test_symptoms_and_emergencies_go_to_ai(self):
        for text in ('I have fever and cough for 3 days', 'severe chest pain dr jaima',
                     'what does high wbc in my cbc mean', 'hello'):
            with self.subTest(text=text):
                result = self.ask(text)
                self.assertTrue(result is None or not result['actions'].get('lab_tests'))

    def test_existing_flow_still_works(self):
        result = self.ask('show cardiologists')
        message = ChatMessage(role='model', text=result['reply'], actions=result['actions'])
        result = self.ask('doctor 1', message)
        self.assertEqual(result['actions']['show_slots'], self.jaima.pk)
        message = ChatMessage(role='model', text=result['reply'], actions=result['actions'])
        result = self.ask('slot 1', message)
        self.assertEqual(result['actions']['selected_doctor'], self.jaima.pk)


class ChatEndpointTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.user = get_user_model().objects.create_user('patient1', password='Str0ng!Passw0rd')
        Doctor.objects.create(full_name='Dr. Jaima Sadia', specialty='Cardiologist', qualifications='MBBS',
                              hospital='Square', experience_years=5, consultation_fee=Decimal('500'))

    def test_typed_doctor_request_is_saved_without_gemini(self):
        client = APIClient()
        client.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(self.user)['token'])
        response = client.post('/api/ai-chat/', {'query': 'book appointment dr jaima'}, format='json')
        self.assertEqual(response.status_code, 200, response.content)
        self.assertEqual(response.data['actions_version'], 2)
        self.assertIn('doctor_profile', response.data['actions'])
        self.assertEqual(ChatSession.objects.count(), 1)
