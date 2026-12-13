from datetime import time
from decimal import Decimal
from unittest import mock

from django.contrib.auth import get_user_model
from django.test import TestCase
from rest_framework.test import APIClient

from doctors.models import Doctor, DoctorSlot
from patients.authentication import issue_session
from patients.models import FamilyMember, PatientHealthProfile
from . import understanding as nl
from .conversation_actions import direct_reply
from .gemini_service import _validated_reply
from .models import ChatMessage, ChatSession


def msg(result):
    return ChatMessage(role='model', text=result['reply'], actions=result['actions'])


class NaturalChoiceTests(TestCase):
    """Spoken or casual replies to the options on screen."""

    @classmethod
    def setUpTestData(cls):
        cls.anita = Doctor.objects.create(full_name='Dr. Anita Marium Islam', specialty='Cardiologist',
                                          qualifications='MBBS', hospital='Evercare', experience_years=9,
                                          consultation_fee=Decimal('900'), rating=Decimal('4.9'), rating_count=50)
        cls.borhan = Doctor.objects.create(full_name='Dr. Borhan Uddin Ahmad', specialty='Cardiologist',
                                           qualifications='MBBS', hospital='Evercare', experience_years=12,
                                           consultation_fee=Decimal('800'), rating=Decimal('4.5'), rating_count=20)
        for day, hour in (('Saturday', 9), ('Saturday', 17), ('Monday', 15)):
            DoctorSlot.objects.create(doctor=cls.borhan, day_of_week=day, start_time=time(hour),
                                      consultation_type='video')

    def doctors_list(self):
        offer = ChatMessage(role='model', text='See a cardiologist?', actions={'offer_doctors': 'Cardiologist'})
        result = direct_reply('yes please show me', None, offer)
        self.assertEqual(result['actions']['show_doctors'], 'Cardiologist')
        return result

    def test_yes_variants_show_the_list(self):
        offer = ChatMessage(role='model', text='See a cardiologist?', actions={'offer_doctors': 'Cardiologist'})
        for text in ('yes', 'Yeah sure.', 'ok show them', 'হ্যাঁ দেখাও', 'show me the doctors'):
            with self.subTest(text=text):
                self.assertIn('show_doctors', direct_reply(text, None, offer)['actions'])
        self.assertNotIn('show_doctors', (direct_reply('no thanks', None, offer) or {'actions': {}})['actions'])

    def test_ordinals_and_names_pick_a_doctor(self):
        listing = self.doctors_list()
        for text, doctor in (('the second one', self.borhan), ('number two please', self.borhan),
                             ('first', self.anita), ('I want the first doctor', self.anita),
                             ('Borhan', self.borhan), ('the anita one', self.anita), ('দ্বিতীয়টা', self.borhan)):
            with self.subTest(text=text):
                result = direct_reply(text, None, msg(listing))
                self.assertIsNotNone(result, text)
                self.assertIn(doctor.full_name, result['reply'])

    def test_slot_by_spoken_time_and_booking(self):
        listing = self.doctors_list()
        slots = direct_reply('second', None, msg(listing))
        by_time = {(s.day_of_week, s.start_time.hour): s.pk for s in DoctorSlot.objects.filter(doctor=self.borhan)}
        for text, expected in (('Saturday 5 pm', by_time[('Saturday', 17)]),
                               ('the evening one', by_time[('Saturday', 17)]),
                               ('monday', by_time[('Monday', 15)]),
                               ('slot one', slots['actions']['slot_ids'][0])):
            with self.subTest(text=text):
                chosen = direct_reply(text, None, msg(slots))
                self.assertEqual(chosen['actions']['selected_slot'], expected)
        chosen = direct_reply('Saturday 5 pm', None, msg(slots))
        for text in ('yes book it', 'confirm', 'okay'):
            with self.subTest(text=text):
                self.assertTrue(direct_reply(text, None, msg(chosen))['actions'].get('open_booking'))
        self.assertIn('show_slots', direct_reply('change the time', None, msg(chosen))['actions'])

    def test_symptom_sentences_are_not_choices(self):
        self.assertIsNone(nl.ordinal('I have had fever for 2 days', 5))
        self.assertIsNone(nl.ordinal('my son is 3 years old', 5))

    def test_ai_reply_parsing(self):
        r = _validated_reply('```json\n{"reply":"Hi **there**","intent":"emergency","emergency_level":"critical","choice":2}\n```')
        self.assertEqual(r['emergency_level'], 'critical')
        self.assertEqual(r['reply'], 'Hi there')
        self.assertEqual(r['choice'], 2)


class ChatViewUnderstandingTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.user = get_user_model().objects.create_user('pat', password='Str0ng!Passw0rd')
        PatientHealthProfile.objects.create(patient=cls.user, gender='Female')
        cls.doc = Doctor.objects.create(full_name='Dr. Anita Islam', specialty='Cardiologist', qualifications='MBBS',
                                        hospital='Evercare', experience_years=5, consultation_fee=Decimal('500'))

    def setUp(self):
        self.client = APIClient()
        self.client.credentials(HTTP_AUTHORIZATION='Bearer ' + issue_session(self.user)['token'])

    def test_call_999_needs_no_ai(self):
        with mock.patch('ai_assistant.views.generate_ai_response') as ai:
            r = self.client.post('/api/ai-chat/', {'query': 'please call an ambulance'}, format='json')
        ai.assert_not_called()
        self.assertEqual(r.data['actions']['emergency_level'], 'critical')

    def test_critical_level_from_ai(self):
        fake = {'reply': 'Calling 999.', 'intent': 'emergency', 'emergency_level': 'critical', 'choice': None,
                'doctor_recommendation': None, 'medicines': None, 'tests': []}
        with mock.patch('ai_assistant.views.generate_ai_response', return_value=fake) as ai:
            r = self.client.post('/api/ai-chat/', {'query': 'my father collapsed and is not waking up'}, format='json')
        self.assertEqual(r.status_code, 200, r.content)
        self.assertTrue(r.data['actions']['emergency_call'])
        self.assertEqual(r.data['actions']['emergency_level'], 'critical')
        self.assertIn('sex Female', ai.call_args.kwargs['profile'])

    def test_ai_resolves_free_form_choice(self):
        session = ChatSession.objects.create(user=self.user, title='t')
        ChatMessage.objects.create(session=session, user=self.user, role='model', text='Doctors',
                                   actions={'show_doctors': 'Cardiologist', 'doctor_ids': [self.doc.pk]})
        fake = {'reply': 'Okay.', 'intent': 'selection', 'emergency_level': 'none', 'choice': 1,
                'doctor_recommendation': None, 'medicines': None, 'tests': []}
        with mock.patch('ai_assistant.views.generate_ai_response', return_value=fake) as ai:
            r = self.client.post('/api/ai-chat/', {'query': 'the lady from evercare',
                                                   'session_id': str(session.pk)}, format='json')
        self.assertIn('Dr. Anita Islam', ai.call_args.kwargs['options'][0])
        self.assertIn('Dr. Anita Islam', r.data['reply'])


class EmergencyContactsTests(TestCase):
    def setUp(self):
        User = get_user_model()
        self.owner = User.objects.create_user('owner', password='Str0ng!Passw0rd', first_name='Jaima')
        PatientHealthProfile.objects.create(patient=self.owner, phone_number='01700000000')
        self.client = APIClient()
        self.token = issue_session(self.owner)['token']
        self.client.credentials(HTTP_AUTHORIZATION='Bearer ' + self.token)

    def test_family_phone_and_contacts(self):
        bad = self.client.post('/api/patient/profile/family/', {'full_name': 'Ammu', 'relationship': 'Mother',
                                                                'phone_number': 'call me'}, format='json')
        self.assertEqual(bad.status_code, 400)
        ok = self.client.post('/api/patient/profile/family/', {'full_name': 'Ammu', 'relationship': 'Mother',
                                                               'phone_number': '+880 1711-222333'}, format='json')
        self.assertEqual(ok.status_code, 201, ok.content)
        self.assertEqual(ok.data['phone_number'], '+8801711222333')
        self.client.post('/api/patient/profile/family/', {'full_name': 'Rafi', 'relationship': 'Brother',
                                                          'phone_number': '01800000000', 'emergency_contact': False},
                         format='json')
        data = self.client.get('/api/patient/emergency-contacts/').data
        self.assertEqual(data['emergency_number'], '999')
        self.assertEqual([c['name'] for c in data['contacts']], ['Ammu'])

    def test_family_profile_sees_account_holder(self):
        member = FamilyMember.objects.create(owner=self.owner, full_name='Ammu', relationship='Mother',
                                             phone_number='01711222333')
        switched = self.client.post(f'/api/patient/profile/family/{member.pk}/switch/').data
        other = APIClient()
        other.credentials(HTTP_AUTHORIZATION='Bearer ' + switched['token'])
        contacts = other.get('/api/patient/emergency-contacts/').data['contacts']
        self.assertEqual(contacts[0]['phone'], '01700000000')
        self.assertNotIn('Ammu', [c['name'] for c in contacts])
