import hashlib
import secrets
from datetime import timedelta
from django.utils import timezone
from rest_framework.authentication import BaseAuthentication, get_authorization_header
from rest_framework.exceptions import AuthenticationFailed, PermissionDenied
from .models import AccountSession, ReportDownloadTicket
from django.db import transaction


def digest(value):
    return hashlib.sha256(value.encode('utf-8')).hexdigest()


def role_for(user):
    return 'admin' if user.is_staff or user.is_superuser else 'patient'


def issue_session(user):
    role = role_for(user)
    token = secrets.token_urlsafe(32)
    AccountSession.objects.filter(user=user, expires_at__lte=timezone.now()).delete()
    session = AccountSession.objects.create(user=user, role=role, token_digest=digest(token), password_fingerprint=digest(user.password),
        expires_at=timezone.now() + timedelta(hours=12) if role == 'admin' else timezone.now() + timedelta(days=7))
    return {'token': token, 'role': role, 'username': user.get_username(),
            'expires_at': session.expires_at.isoformat()}


class AccountAuthentication(BaseAuthentication):
    def authenticate_header(self, request):
        return 'Bearer'

    def authenticate(self, request):
        parts = get_authorization_header(request).split()
        if not parts:
            return None
        if len(parts) != 2 or parts[0].lower() != b'bearer' or len(parts[1]) > 128:
            raise AuthenticationFailed('Invalid session credentials.')
        try:
            token = parts[1].decode('ascii')
        except UnicodeError:
            raise AuthenticationFailed('Invalid session credentials.') from None
        session = AccountSession.objects.select_related('user').filter(token_digest=digest(token),
            expires_at__gt=timezone.now(), user__is_active=True).first()
        if session is None or session.role != role_for(session.user) or not secrets.compare_digest(session.password_fingerprint, digest(session.user.password)):
            raise AuthenticationFailed('Your session has expired. Log in again.')
        return session.user, session


class PatientAuthentication(AccountAuthentication):
    def authenticate(self, request):
        result = super().authenticate(request)
        if result is not None and role_for(result[0]) != 'patient':
            raise PermissionDenied('A patient account is required.')
        return result


class AdminAuthentication(AccountAuthentication):
    def authenticate(self, request):
        result = super().authenticate(request)
        if result is not None and role_for(result[0]) != 'admin':
            raise PermissionDenied('An administrator account is required.')
        return result


class ReportTicketAuthentication(BaseAuthentication):
    """One-use, one-report grant for the external PDF viewer; no account token in URL."""
    def authenticate_header(self, request):
        return 'Bearer'

    @transaction.atomic
    def authenticate(self, request):
        value = request.query_params.get('ticket')
        if not value or len(value) > 128:
            return None
        booking_id = request.parser_context['kwargs']['booking_id']
        ticket = ReportDownloadTicket.objects.select_for_update().select_related('session__user').filter(
            token_digest=digest(value), booking_id=booking_id, expires_at__gt=timezone.now()).first()
        if ticket is None:
            raise AuthenticationFailed('The download link has expired. Open the report again in CareLink.')
        session = ticket.session
        user = session.user
        if (not user.is_active or role_for(user) != 'patient' or session.role != 'patient' or
                session.expires_at <= timezone.now() or not secrets.compare_digest(session.password_fingerprint, digest(user.password))):
            raise AuthenticationFailed('Your session has expired.')
        ticket.delete()
        return user, session
