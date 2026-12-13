import hashlib
import secrets
from datetime import timedelta
from django.utils import timezone
from rest_framework.authentication import BaseAuthentication, get_authorization_header
from rest_framework.exceptions import AuthenticationFailed, PermissionDenied
from .models import AccountSession, ReportDownloadTicket, FamilyMember
from django.db import transaction
from django.db.models import Exists, OuterRef
from django.core.exceptions import ObjectDoesNotExist


def digest(value):
    return hashlib.sha256(value.encode('utf-8')).hexdigest()


def role_for(user):
    return 'admin' if user.is_staff or user.is_superuser else 'patient'


def issue_session(user, parent_session=None):
    role = role_for(user)
    token = secrets.token_urlsafe(32)
    AccountSession.objects.filter(user=user, expires_at__lte=timezone.now()).delete()
    session = AccountSession.objects.create(user=user, role=role, token_digest=digest(token), password_fingerprint=digest(user.password),
        parent_session=parent_session, expires_at=parent_session.expires_at if parent_session else (timezone.now() + timedelta(hours=12) if role == 'admin' else timezone.now() + timedelta(days=7)))
    return {'token': token, 'role': role, 'username': user.get_username(),
            'expires_at': session.expires_at.isoformat()}


def valid_session(session, managed=None, linked=None, parent_managed=None):
    """managed/linked/parent_managed may be precomputed (see authenticate) to save queries."""
    if session is None:
        return False
    user = session.user
    if (not user.is_active or session.expires_at <= timezone.now() or
            session.role != role_for(user) or
            not secrets.compare_digest(session.password_fingerprint, digest(user.password))):
        return False
    if session.parent_session_id:
        try:
            parent = session.parent_session
        except ObjectDoesNotExist:
            return False
        if linked is None:
            linked = FamilyMember.objects.filter(owner=parent.user, patient=user).exists()
        return (parent.parent_session_id is None and parent.role == 'patient' and
                session.role == 'patient' and valid_session(parent, managed=parent_managed) and linked)
    # Managed identities must never receive independent account sessions.
    if managed is None:
        managed = FamilyMember.objects.filter(patient=user).exists()
    return not managed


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
        token_digest = digest(token)
        from config.fast_cache import cached_session, remember_session
        session = cached_session(token_digest)
        if session is not None:
            # Validated within the last few seconds; logout, password change
            # and profile switches remove it from the cache immediately.
            if session.expires_at > timezone.now() and session.user.is_active:
                return session.user, session
        # One database round-trip per request: the family checks run as subqueries.
        session = (AccountSession.objects.select_related('user', 'parent_session__user')
                   .annotate(_managed=Exists(FamilyMember.objects.filter(patient=OuterRef('user'))),
                             _linked=Exists(FamilyMember.objects.filter(owner=OuterRef('parent_session__user'),
                                                                        patient=OuterRef('user'))),
                             _parent_managed=Exists(FamilyMember.objects.filter(
                                 patient=OuterRef('parent_session__user'))))
                   .filter(token_digest=token_digest, expires_at__gt=timezone.now(), user__is_active=True).first())
        if session is None or not valid_session(session, managed=session._managed, linked=session._linked,
                                                parent_managed=session._parent_managed):
            raise AuthenticationFailed('Your session has expired. Log in again.')
        remember_session(session)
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
        if session.role != 'patient' or not valid_session(session):
            raise AuthenticationFailed('Your session has expired.')
        ticket.delete()
        return user, session
