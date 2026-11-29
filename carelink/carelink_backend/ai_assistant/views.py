from uuid import UUID
from django.conf import settings
from django.contrib.auth import get_user_model
from django.db import transaction
from django.db.models import Count
from rest_framework.exceptions import NotFound, PermissionDenied, APIException, ValidationError
from rest_framework.parsers import MultiPartParser, FormParser, JSONParser
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView
from .gemini_service import AIServiceError, generate_ai_response
from .models import ChatMessage, ChatSession
from .serializers import ChatRequestSerializer, ChatMessageSerializer, ChatSessionSerializer


FIXED_PATIENT_ID = 1


class ServiceUnavailable(APIException):
    status_code = 503


class FixedPatientView(APIView):
    authentication_classes = []
    permission_classes = [AllowAny]

    def initial(self, request, *args, **kwargs):
        super().initial(request, *args, **kwargs)
        if not settings.DEBUG:
            raise PermissionDenied('Fixed-patient chat is for local development only.')
        self.patient = get_user_model().objects.filter(pk=FIXED_PATIENT_ID, is_active=True,
                                                       is_staff=False, is_superuser=False).first()
        if self.patient is None:
            raise ServiceUnavailable('An active non-staff patient with ID 1 is required.')

    def get_session(self, session_id):
        try:
            session_id = UUID(str(session_id))
        except (ValueError, TypeError, AttributeError):
            raise ValidationError({'session_id': 'Invalid session ID.'})
        session = ChatSession.objects.filter(pk=session_id, user=self.patient).first()
        if session is None:
            raise NotFound('Chat session not found.')
        return session


class AIChatView(FixedPatientView):
    parser_classes = [MultiPartParser, FormParser, JSONParser]

    def post(self, request):
        serializer = ChatRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        query = data['query']
        image = data.get('file')
        session = self.get_session(data['session_id']) if 'session_id' in data else None
        history = []
        if session:
            previous = session.messages.filter(user=self.patient).order_by('-created_at', '-id')[:4]
            history = list(reversed([{'role': m.role, 'text': m.text[:2000]} for m in previous]))
        try:
            result = generate_ai_response(query, image_file=image, history=history)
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
                    title=query[:60] or 'Prescription Analysis')
            ChatMessage.objects.create(session=session, user=self.patient, role='user',
                text=query or 'Prescription upload', has_attachment=bool(image))
            bot = ChatMessage.objects.create(session=session, user=self.patient, role='model',
                text=result['reply'], medicines=result.get('medicines'),
                doctor_recommendation=result.get('doctor_recommendation'))
            session.save(update_fields=['updated_at'])
        return Response({**result, 'message_id': str(bot.pk), 'session_id': str(session.pk),
                         'session_title': session.title, 'user_id': self.patient.pk,
                         'created_at': bot.created_at.isoformat()})


class ChatHistoryView(FixedPatientView):
    def get(self, request):
        session = self.get_session(request.query_params.get('session_id'))
        messages = session.messages.filter(user=self.patient)
        return Response({'user_id': self.patient.pk, 'session_id': str(session.pk),
                         'session_title': session.title, 'messages': ChatMessageSerializer(messages, many=True).data})


class ChatSessionsView(FixedPatientView):
    def get(self, request):
        sessions = ChatSession.objects.filter(user=self.patient).annotate(message_count=Count('messages')).filter(message_count__gt=0)
        return Response({'user_id': self.patient.pk, 'sessions': ChatSessionSerializer(sessions, many=True).data})

    def delete(self, request):
        session = self.get_session(request.query_params.get('session_id'))
        session.delete()
        return Response({'message': 'Chat deleted.'})
