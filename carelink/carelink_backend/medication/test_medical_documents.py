from datetime import timedelta
from io import BytesIO
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from django.utils import timezone
from PIL import Image
from rest_framework.test import APIClient

from ai_assistant.gemini_service import AIServiceError
from ai_assistant.models import ChatSession, ChatMessage
from medication.models import MedicalDocument, Prescription

DOCS = '/api/patient/profile/documents/'
RX = '/api/patient/profile/prescriptions/'
CHAT = '/api/ai-chat/'


def photo():
    buffer = BytesIO()
    Image.new('RGB', (400, 400), 'white').save(buffer, format='PNG')
    return SimpleUploadedFile('sample.png', buffer.getvalue(), content_type='image/png')


class MedicalDocumentTests(TestCase):
    def setUp(self):
        self.user = get_user_model().objects.create_user(username='doc_owner')
        self.other = get_user_model().objects.create_user(username='other_patient')
        self.client = APIClient()
        self.client.force_authenticate(user=self.user)
        self.other_client = APIClient()
        self.other_client.force_authenticate(user=self.other)

    def test_manual_report_view_delete_and_isolation(self):
        file = photo()
        original = file.read()
        file.seek(0)
        response = self.client.post(DOCS, {'file': file}, format='multipart')
        self.assertEqual(response.status_code, 201, response.data)
        pk = response.data['id']
        url = f'{DOCS}{pk}/'
        response = self.client.get(url)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.content, original)
        self.assertEqual(response['Content-Type'], 'image/png')
        self.assertIn('no-store', response['Cache-Control'])
        self.assertEqual(self.other_client.get(url).status_code, 404)
        self.assertEqual(self.other_client.delete(url).status_code, 404)
        self.assertEqual(self.other_client.patch(url, {'kind': 'prescription'}, format='json').status_code, 404)
        self.assertIn(pk, [d['id'] for d in self.client.get(DOCS).data['results']])
        self.assertEqual(self.client.delete(url).status_code, 204)
        self.assertEqual(self.client.get(url).status_code, 404)

    def test_rejects_invalid_image(self):
        invalid = SimpleUploadedFile('bad.png', b'not an image', content_type='image/png')
        self.assertEqual(self.client.post(DOCS, {'file': invalid}, format='multipart').status_code, 400)
        self.assertFalse(MedicalDocument.objects.exists())

    @patch('ai_assistant.views.generate_ai_response')
    def test_ai_prescription_is_saved_viewable_and_deletable(self, ai):
        ai.return_value = {'reply': 'Prescription identified.', 'intent': 'prescription', 'attachment_kind': 'prescription',
                           'emergency_level': 'none', 'medicines': [], 'tests': [], 'doctor_recommendation': None}
        response = self.client.post(CHAT, {'file': photo(), 'query': 'My prescription'}, format='multipart')
        self.assertEqual(response.status_code, 200, response.data)
        row = self.client.get(RX).data['results'][0]
        self.assertIsNotNone(row['document_id'])
        url = f"{DOCS}{row['document_id']}/"
        self.assertEqual(self.client.get(url).status_code, 200)
        self.assertEqual(self.other_client.get(url).status_code, 404)
        self.assertEqual(self.client.get(DOCS).data['results'], [])
        # Deleting a conversation doesn't silently delete medical records.
        self.assertEqual(self.client.delete(CHAT + 'sessions/?session_id=' + response.data['session_id']).status_code, 200)
        self.assertEqual(self.client.get(url).status_code, 200)
        self.assertEqual(self.client.delete(f"/api/medication/prescriptions/{row['id']}/").status_code, 204)
        self.assertFalse(MedicalDocument.objects.exists())
        self.assertFalse(Prescription.objects.exists())

    @patch('ai_assistant.views.generate_ai_response')
    def test_ai_lab_report_and_emergency_independent_classification(self, ai):
        ai.return_value = {'reply': 'Seek medical advice.', 'intent': 'emergency', 'attachment_kind': 'lab_report',
                           'emergency_level': 'urgent', 'medicines': None, 'doctor_recommendation': None}
        response = self.client.post(CHAT, {'file': photo(), 'query': 'Report'}, format='multipart')
        self.assertEqual(response.status_code, 200, response.data)
        self.assertTrue(response.data['actions']['emergency_call'])
        self.assertEqual(self.client.get(DOCS).data['results'][0]['kind'], 'lab_report')
        self.assertFalse(Prescription.objects.exists())

    @patch('ai_assistant.views.generate_ai_response', side_effect=AIServiceError('unavailable'))
    def test_ai_failure_preserves_image_and_allows_classification(self, ai):
        response = self.client.post(CHAT, {'file': photo()}, format='multipart')
        self.assertEqual(response.status_code, 200, response.data)
        row = self.client.get(DOCS).data['results'][0]
        self.assertEqual(row['kind'], 'unclassified')
        self.assertEqual(self.client.patch(f"{DOCS}{row['id']}/", {'kind': 'prescription'}, format='json').status_code, 200)
        self.assertEqual(self.client.get(RX).data['results'][0]['document_id'], row['id'])
        self.assertEqual(self.client.get(DOCS).data['results'], [])

    @patch('medication.views.gemini_service.extract_prescription_data')
    def test_direct_prescription_retained_even_when_analysis_fails(self, extract):
        from medication.services.gemini_service import GeminiUnavailableError
        extract.side_effect = GeminiUnavailableError('unavailable')
        response = self.client.post('/api/medication/prescriptions/analyze/', {'image': photo()}, format='multipart')
        self.assertEqual(response.status_code, 503, response.data)
        row = self.client.get(RX).data['results'][0]
        self.assertIsNotNone(row['document_id'])
        self.assertEqual(self.client.get(f"{DOCS}{row['document_id']}/").status_code, 200)

    def test_recent_chat_order(self):
        first = ChatSession.objects.create(user=self.user, title='First')
        second = ChatSession.objects.create(user=self.user, title='Second')
        for session in (first, second):
            ChatMessage.objects.create(user=self.user, session=session, role='user', text='Hello')
        ChatSession.objects.filter(pk=second.pk).update(updated_at=timezone.now() - timedelta(days=1))
        ChatSession.objects.filter(pk=first.pk).update(updated_at=timezone.now())
        rows = self.client.get(CHAT + 'sessions/').data['sessions']
        self.assertEqual([r['id'] for r in rows], [str(first.pk), str(second.pk)])
