import re
import secrets
from django.contrib.auth import authenticate, get_user_model
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import IntegrityError, transaction
from django.utils import timezone
from rest_framework import serializers, status
from rest_framework.exceptions import AuthenticationFailed, ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView
from .authentication import AccountAuthentication, AdminAuthentication, digest, issue_session, role_for
from .models import AccountSession, PatientHealthProfile
from .serializers import PatientHealthProfileSerializer


def check_password_rules(password, user=None):
    if not (8 <= len(password) <= 128 and re.search(r'[A-Z]', password) and re.search(r'[a-z]', password)
            and re.search(r'\d', password) and re.search(r'[^\w\s]', password)):
        raise ValidationError({'password': 'Use 8–128 characters with uppercase, lowercase, number and special character.'})
    try:
        validate_password(password, user=user)
    except DjangoValidationError as exc:
        raise ValidationError({'password': list(exc.messages)}) from None


class PrivateView(APIView):
    def finalize_response(self, request, response, *args, **kwargs):
        response = super().finalize_response(request, response, *args, **kwargs)
        response['Cache-Control'] = 'private, no-store'
        return response


class PublicAuthView(PrivateView):
    authentication_classes = []
    permission_classes = [AllowAny]
    throttle_classes = [ScopedRateThrottle]


class RegistrationSerializer(PatientHealthProfileSerializer):
    full_name = serializers.CharField(max_length=150)
    email = serializers.EmailField(max_length=254)
    username = serializers.RegexField(r'^[a-zA-Z0-9_.-]{3,30}$', max_length=30)
    password = serializers.CharField(write_only=True, trim_whitespace=False, max_length=128)
    confirm_password = serializers.CharField(write_only=True, trim_whitespace=False, max_length=128)
    consent = serializers.BooleanField()
    class Meta(PatientHealthProfileSerializer.Meta):
        fields = PatientHealthProfileSerializer.Meta.fields + ('full_name', 'email', 'username', 'password', 'confirm_password', 'consent')

    def validate(self, data):
        if not data['consent']:
            raise ValidationError({'consent': 'Please confirm the account data-use notice.'})
        for field in ('phone_number', 'date_of_birth', 'gender', 'height_cm', 'weight_kg', 'blood_group'):
            if data.get(field) in (None, ''):
                raise ValidationError({field: 'This field is required.'})
        data['full_name'] = ' '.join(data['full_name'].split())
        if not data['full_name']:
            raise ValidationError({'full_name': 'Enter your full name.'})
        data['username'] = data['username'].lower()
        data['email'] = data['email'].strip().lower()
        User = get_user_model()
        if User.objects.filter(username__iexact=data['username']).exists():
            raise ValidationError({'username': 'This username is already in use.'})
        if User.objects.filter(email__iexact=data['email']).exists():
            raise ValidationError({'email': 'An account with this email already exists. Log in or recover your account.'})
        if data['password'] != data['confirm_password']:
            raise ValidationError({'confirm_password': 'Passwords do not match.'})
        check_password_rules(data['password'], User(username=data['username'], email=data['email'], first_name=data['full_name']))
        return data


class RegisterView(PublicAuthView):
    throttle_scope = 'account_register'
    def post(self, request):
        serializer = RegistrationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = dict(serializer.validated_data)
        name = data.pop('full_name').split(maxsplit=1)
        email, username, password = (data.pop(k) for k in ('email','username','password'))
        data.pop('confirm_password'); data.pop('consent')
        recovery = secrets.token_urlsafe(24)
        try:
            with transaction.atomic():
                user = get_user_model().objects.create_user(username=username, email=email,
                    first_name=name[0], last_name=name[1] if len(name)>1 else '', password=password,
                    is_staff=False, is_superuser=False)
                profile = PatientHealthProfile.objects.create(patient=user, consent_at=timezone.now(), recovery_digest=digest(recovery), **data)
                result = issue_session(user)
        except IntegrityError:
            raise ValidationError({'username': 'This username is already in use.'}) from None
        result['recovery_code'] = recovery
        result['profile'] = {'display_name': user.get_full_name(), 'email': user.email,
            **PatientHealthProfileSerializer(profile).data, 'age': profile.age, 'bmi': profile.bmi}
        return Response(result, status=status.HTTP_201_CREATED)


class LoginSerializer(serializers.Serializer):
    # Accepts a username or the account email address.
    username = serializers.CharField(max_length=254)
    password = serializers.CharField(write_only=True, trim_whitespace=False, max_length=128)


def resolve_login_name(identifier):
    """Map what the person typed to the stored Django username.

    Exact usernames keep priority (older accounts may be case-sensitive). Registrations
    are stored in lowercase, so "Jaima" must still find "jaima". An email address is
    accepted when it belongs to exactly one account.
    """
    User = get_user_model()
    identifier = identifier.strip()
    if not identifier:
        return identifier
    if User.objects.filter(username=identifier).exists():
        return identifier
    matches = list(User.objects.filter(username__iexact=identifier).values_list('username', flat=True)[:2])
    if len(matches) == 1:
        return matches[0]
    if '@' in identifier:
        matches = list(User.objects.filter(email__iexact=identifier).values_list('username', flat=True)[:2])
        if len(matches) == 1:
            return matches[0]
    return identifier


class PatientLoginView(PublicAuthView):
    throttle_scope = 'account_login'
    role = 'patient'
    def post(self, request):
        serializer = LoginSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        username = resolve_login_name(data['username'])
        user = authenticate(request, username=username, password=data['password'])
        if user is None or not user.is_active:
            raise AuthenticationFailed('Invalid username or password.')
        if self.role is not None and role_for(user) != self.role:
            raise AuthenticationFailed('This account cannot sign in here.')
        return Response(issue_session(user))


class LoginView(PatientLoginView):
    # Determine role only from the authenticated Django account.
    role = None


class AdminLoginView(PatientLoginView):
    role = 'admin'


class SessionView(PrivateView):
    authentication_classes = [AccountAuthentication]
    permission_classes = [IsAuthenticated]
    def get(self, request):
        return Response({'role': role_for(request.user), 'username': request.user.get_username(),
                         'expires_at': request.auth.expires_at.isoformat()})


class LogoutView(SessionView):
    def post(self, request):
        session = request.auth
        (session.parent_session if session.parent_session_id else session).delete()
        return Response(status=204)


class RecoverySerializer(serializers.Serializer):
    username = serializers.CharField(max_length=150)
    recovery_code = serializers.CharField(max_length=128, write_only=True)
    password = serializers.CharField(max_length=128, write_only=True, trim_whitespace=False)
    confirm_password = serializers.CharField(max_length=128, write_only=True, trim_whitespace=False)


class RecoverView(PublicAuthView):
    throttle_scope = 'account_recover'
    @transaction.atomic
    def post(self, request):
        serializer = RecoverySerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        username = resolve_login_name(data['username'])
        user = get_user_model().objects.select_for_update().filter(username=username, is_active=True, is_staff=False, is_superuser=False).first()
        profile = PatientHealthProfile.objects.select_for_update().filter(patient=user).first() if user else None
        if profile is None or not profile.recovery_digest or not secrets.compare_digest(profile.recovery_digest, digest(data['recovery_code'])):
            raise ValidationError({'detail': 'Invalid username or recovery code.'})
        if data['password'] != data['confirm_password']:
            raise ValidationError({'confirm_password': 'Passwords do not match.'})
        check_password_rules(data['password'], user)
        user.set_password(data['password']); user.save(update_fields=['password'])
        AccountSession.objects.filter(user=user).delete()
        code = secrets.token_urlsafe(24)
        profile.recovery_digest = digest(code); profile.save(update_fields=['recovery_digest'])
        return Response({'recovery_code': code})


class AdminOverviewView(PrivateView):
    authentication_classes = [AdminAuthentication]
    permission_classes = [IsAuthenticated]
    def get(self, request):
        from doctors.models import Appointment
        from labs.models import LabBooking
        from medicines.cart_models import MedicineOrder
        models = [('appointments', Appointment), ('lab_bookings', LabBooking), ('medicine_orders', MedicineOrder)]
        return Response({'username': request.user.get_username(), 'counts': {
            label: model.objects.count() for label, model in models
            if request.user.has_perm(f'{model._meta.app_label}.view_{model._meta.model_name}')
        }})
