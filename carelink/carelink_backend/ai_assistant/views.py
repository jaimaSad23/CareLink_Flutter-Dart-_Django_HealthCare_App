from uuid import UUID
from django.db import transaction
from django.db.models import Count
from rest_framework.exceptions import NotFound, APIException, ValidationError
from rest_framework.parsers import MultiPartParser, FormParser, JSONParser
from rest_framework.permissions import IsAuthenticated
from patients.authentication import PatientAuthentication
from rest_framework.response import Response
from rest_framework.views import APIView
import re

from .conversation_actions import direct_reply, options_on_screen, plain, prepare_actions
from .display_text import friendly_text
from .command_actions import lab_reply, medicine_reply, payment_reply, NEGATIVE
from .entity_lookup import EMERGENCY_RE, SYMPTOM_RE, words_of
from .gemini_service import AIServiceError, generate_ai_response, patient_context

CALL_999_RE = re.compile(
    r'\b(?:call|dial|ring|phone)\s+(?:an?\s+|the\s+)?(?:999|ambulance|emergency)\b|\b999\s+(?:call|now)\b|'
    r'৯৯৯|অ্যাম্বুলেন্স ডাক', re.I)
from .models import ChatMessage, ChatSession
from medication.documents import store_image, classify_document
from .serializers import ChatRequestSerializer, ChatMessageSerializer, ChatSessionSerializer


class ServiceUnavailable(APIException):
    status_code = 503


class PatientChatView(APIView):
    authentication_classes = [PatientAuthentication]
    permission_classes = [IsAuthenticated]

    def initial(self, request, *args, **kwargs):
        super().initial(request, *args, **kwargs)
        self.patient = request.user

    def get_session(self, session_id):
        try:
            session_id = UUID(str(session_id))
        except (ValueError, TypeError, AttributeError):
            raise ValidationError({'session_id': 'Invalid session ID.'})
        session = ChatSession.objects.filter(pk=session_id, user=self.patient).first()
        if session is None:
            raise NotFound('Chat session not found.')
        return session


class AIChatView(PatientChatView):
    parser_classes = [MultiPartParser, FormParser, JSONParser]

    def post(self, request):
        serializer = ChatRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        query = data['query']
        image = data.get('file')
        session = self.get_session(data['session_id']) if 'session_id' in data else None
        document = store_image(self.patient, image) if image else None
        history = []
        latest = None
        if session:
            previous = session.messages.filter(user=self.patient).order_by('-created_at', '-id')[:12]
            latest = session.messages.filter(user=self.patient, role='model').order_by('-created_at', '-id').first()
            history = list(reversed([{'role': m.role, 'text': m.text[:2000]} for m in previous]))
        action_result = None
        if not image and not NEGATIVE.search(query or '') and CALL_999_RE.search(query or ''):
            action_result = plain('Opening 999 now: press the green call button, then tell them your location '
                                  'and what happened. If you can, unlock the door and keep someone with you.',
                                  {'emergency_call': True, 'emergency_level': 'critical'})
        # Lab/booking mutations are executed under the same transaction as the chat.
        # Do not divert actual emergency messages into a pending commerce flow.
        normalized_query = ' '.join(words_of(query))
        lab_candidate = not image and not action_result and not EMERGENCY_RE.search(normalized_query) and not SYMPTOM_RE.search(normalized_query)
        if lab_candidate or (not image and query.strip().lower().startswith('checkout payment')):
            with transaction.atomic():
                if session:
                    session = ChatSession.objects.select_for_update().filter(pk=session.pk, user=self.patient).first()
                    if session is None:
                        raise NotFound('Chat session was deleted.')
                    latest = session.messages.filter(user=self.patient, role='model').order_by('-created_at', '-id').first()
                action_result = payment_reply(self.patient, query, latest)
                if action_result is not None:
                    return self.save_result(session, query, image, action_result, latest=latest)
                if latest and latest.medicines and (latest.actions or {}).get('tests') and re.fullmatch(r'\s*(?:please )?add(?: it| all)?[.!]?\s*', query, re.I):
                    action_result = {**plain('Do you mean the prescribed medicines or lab tests? Say “add medicines” or name the lab test.', latest.actions), 'medicines': latest.medicines}
                # Explicit medicine requests take priority when a prescription contains both tests and medicines.
                if latest and (latest.actions or {}).get('medicine_pending'):
                    action_result = medicine_reply(self.patient, query, latest, request)
                elif re.search(r'\b(?:medicine|medicines|tablet|capsule)\b', query, re.I):
                    action_result = medicine_reply(self.patient, query, latest, request)
                action_result = action_result or lab_reply(self.patient, query, latest)
                action_result = action_result or medicine_reply(self.patient, query, latest, request)
                if action_result is not None:
                    return self.save_result(session, query, image, action_result, latest=latest)
        action_result = action_result or direct_reply(query, image, latest)
        try:
            if action_result:
                result = action_result
            else:
                kind, options = options_on_screen(latest.actions if latest else None)
                result = generate_ai_response(query, image_file=image, history=history,
                                              profile=patient_context(self.patient), options=options)
                if document:
                    document_kind = result.pop('attachment_kind', None) or {'prescription': 'prescription', 'report': 'lab_report'}.get(result.get('intent'))
                    if document_kind in ('prescription', 'lab_report'):
                        classified = classify_document(self.patient, document.pk, document_kind)
                        if classified:
                            document = classified
                        elif not type(document).objects.filter(pk=document.pk, patient=self.patient).exists():
                            document = None
                else:
                    result.pop('attachment_kind', None)
                chosen = None
                if not image and result.get('choice') and kind and result.get('emergency_level', 'none') == 'none':
                    # The patient picked an on-screen option in their own words.
                    chosen = direct_reply(f"number {result['choice']}", None, latest)
                result = chosen or prepare_actions(result, image, query)
        except AIServiceError as exc:
            if document:
                result = plain('Your original image was saved in Health Records → Uploaded documents. '
                               'AI analysis is temporarily unavailable. You can classify the image there and try analysis again later.')
            else:
                raise ServiceUnavailable(str(exc)) from exc
        if document and not result.get('actions', {}).get('emergency_call'):
            location = {'prescription': 'My Prescriptions', 'lab_report': 'Health Records / Test Results',
                        'unclassified': 'Health Records / Uploaded documents (choose its type there)'}[document.kind]
            notice = f'Original image saved in {location}.'
            if notice not in result['reply'] and 'Your original image was saved' not in result['reply']:
                result['reply'] += '\n\n' + notice
        return self.save_result(session, query, image, result, latest=latest)

    def save_result(self, session, query, image, result, latest=None):
        # Original uploads are stored separately from the conversation. Lock before writing.
        with transaction.atomic():
            if session:
                session = ChatSession.objects.select_for_update().filter(pk=session.pk, user=self.patient).first()
                if session is None:
                    raise NotFound('Chat session was deleted.')
            else:
                session = ChatSession.objects.create(user=self.patient,
                    title=friendly_text(query)[:60] or 'Medical Document Analysis')
            # Reject stale checkout prompts rather than overwriting a newer selection.
            if result.get('actions', {}).get('doctor_payment_stage') and result['actions'].get('doctor_payment_stage') == 'method':
                current = session.messages.filter(user=self.patient, role='model').order_by('-created_at', '-id').first()
                if (current.pk if current else None) != (latest.pk if latest else None):
                    result = plain('Your selection changed. Review the latest appointment card before continuing.', current.actions if current else {})
            # Keep collection addresses out of the text history sent to Gemini.
            user_text = friendly_text(query) or 'Medical document upload'
            if latest and (latest.actions or {}).get('lab_stage') == 'address' and result.get('actions', {}).get('lab_stage') == 'confirm':
                user_text = 'Home collection address provided.'
            ChatMessage.objects.create(session=session, user=self.patient, role='user',
                text=user_text, has_attachment=bool(image))
            bot = ChatMessage.objects.create(session=session, user=self.patient, role='model',
                text=result['reply'], medicines=result.get('medicines'),
                doctor_recommendation=result.get('doctor_recommendation'), actions=result.get('actions', {}))
            session.save(update_fields=['updated_at'])
        return Response({**result, 'actions_version': 2, 'message_id': str(bot.pk), 'session_id': str(session.pk),
                         'session_title': session.title, 'user_id': self.patient.pk,
                         'created_at': bot.created_at.isoformat()})


class ChatHistoryView(PatientChatView):
    def get(self, request):
        session = self.get_session(request.query_params.get('session_id'))
        messages = session.messages.filter(user=self.patient)
        return Response({'user_id': self.patient.pk, 'session_id': str(session.pk),
                         'session_title': session.title, 'messages': ChatMessageSerializer(messages, many=True).data})


class ChatSessionsView(PatientChatView):
    def get(self, request):
        sessions = ChatSession.objects.filter(user=self.patient).annotate(message_count=Count('messages')).filter(message_count__gt=0).order_by('-updated_at', '-created_at', '-pk')
        return Response({'user_id': self.patient.pk, 'sessions': ChatSessionSerializer(sessions, many=True).data})

    def delete(self, request):
        session = self.get_session(request.query_params.get('session_id'))
        session.delete()
        return Response({'message': 'Chat deleted.'})
