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
from .gemini_service import AIServiceError, generate_ai_response, patient_context

CALL_999_RE = re.compile(
    r'\b(?:call|dial|ring|phone)\s+(?:an?\s+|the\s+)?(?:999|ambulance|emergency)\b|\b999\s+(?:call|now)\b|'
    r'৯৯৯|অ্যাম্বুলেন্স ডাক', re.I)
from .models import ChatMessage, ChatSession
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
        history = []
        latest = None
        if session:
            previous = session.messages.filter(user=self.patient).order_by('-created_at', '-id')[:12]
            latest = session.messages.filter(user=self.patient, role='model').order_by('-created_at', '-id').first()
            history = list(reversed([{'role': m.role, 'text': m.text[:2000]} for m in previous]))
        action_result = None
        if not image and CALL_999_RE.search(query or ''):
            action_result = plain('Opening 999 now: press the green call button, then tell them your location '
                                  'and what happened. If you can, unlock the door and keep someone with you.',
                                  {'emergency_call': True, 'emergency_level': 'critical'})
        action_result = action_result or direct_reply(query, image, latest)
        try:
            if action_result:
                result = action_result
            else:
                kind, options = options_on_screen(latest.actions if latest else None)
                result = generate_ai_response(query, image_file=image, history=history,
                                              profile=patient_context(self.patient), options=options)
                chosen = None
                if result.get('choice') and kind and result.get('emergency_level', 'none') == 'none':
                    # The patient picked an on-screen option in their own words.
                    chosen = direct_reply(f"number {result['choice']}", None, latest)
                result = chosen or prepare_actions(result, image, query)
        except AIServiceError as exc:
            raise ServiceUnavailable(str(exc)) from exc
        # No chat rows are written if the AI request fails. No prescription image is retained.
        with transaction.atomic():
            if session:
                session = ChatSession.objects.select_for_update().filter(pk=session.pk, user=self.patient).first()
                if session is None:
                    raise NotFound('Chat session was deleted.')
            else:
                session = ChatSession.objects.create(user=self.patient,
                    title=friendly_text(query)[:60] or 'Prescription Analysis')
            ChatMessage.objects.create(session=session, user=self.patient, role='user',
                text=friendly_text(query) or 'Prescription upload', has_attachment=bool(image))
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
        sessions = ChatSession.objects.filter(user=self.patient).annotate(message_count=Count('messages')).filter(message_count__gt=0)
        return Response({'user_id': self.patient.pk, 'sessions': ChatSessionSerializer(sessions, many=True).data})

    def delete(self, request):
        session = self.get_session(request.query_params.get('session_id'))
        session.delete()
        return Response({'message': 'Chat deleted.'})
