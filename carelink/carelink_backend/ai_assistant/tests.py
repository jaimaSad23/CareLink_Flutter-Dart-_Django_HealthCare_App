from unittest.mock import patch
from django.contrib.auth import get_user_model
from django.test import override_settings
from rest_framework.test import APITestCase
from .models import ChatSession, ChatMessage
from .gemini_service import AIServiceError


@override_settings(DEBUG=True)
class FixedPatientChatTests(APITestCase):
    def setUp(self):
        User = get_user_model()
        self.patient = User.objects.create_user(id=1, username='test-patient')
        self.other = User.objects.create_user(id=2, username='other-patient')

    @patch('ai_assistant.views.generate_ai_response', return_value={'reply': 'Demo response', 'medicines': None, 'doctor_recommendation': None})
    def test_client_cannot_choose_patient(self, mock):
        response = self.client.post('/api/ai-chat/', {'query': 'Hello', 'user_id': 2}, format='json')
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data['user_id'], 1)
        self.assertEqual(ChatSession.objects.get().user_id, 1)
        self.assertEqual(ChatMessage.objects.filter(user_id=1).count(), 2)

    def test_other_patient_session_is_inaccessible(self):
        session = ChatSession.objects.create(user=self.other)
        self.assertEqual(self.client.get('/api/ai-chat/history/', {'session_id': session.pk}).status_code, 404)
        self.assertEqual(self.client.delete(f'/api/ai-chat/sessions/?session_id={session.pk}').status_code, 404)
        self.assertTrue(ChatSession.objects.filter(pk=session.pk).exists())

    @override_settings(DEBUG=False)
    def test_disabled_in_production(self):
        self.assertEqual(self.client.get('/api/ai-chat/sessions/').status_code, 403)

    @patch('ai_assistant.views.generate_ai_response', side_effect=AIServiceError('Unavailable'))
    def test_failed_ai_response_not_saved(self, mock):
        self.assertEqual(self.client.post('/api/ai-chat/', {'query': 'Hello'}, format='json').status_code, 503)
        self.assertFalse(ChatMessage.objects.exists())

    def test_missing_patient(self):
        self.patient.delete()
        self.assertEqual(self.client.get('/api/ai-chat/sessions/').status_code, 503)
