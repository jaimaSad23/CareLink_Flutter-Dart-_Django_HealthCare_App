"""Authenticated profile hub: private photo, family notes, histories and password change."""
import base64
import re
import uuid
from io import BytesIO
from PIL import Image, ImageOps, UnidentifiedImageError
from django.contrib.auth import get_user_model
from django.db import transaction
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import serializers
from rest_framework.exceptions import ValidationError, PermissionDenied
from rest_framework.parsers import MultiPartParser, FormParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from .auth_views import PrivateView, check_password_rules
from .authentication import PatientAuthentication, issue_session
from .models import PatientHealthProfile, FamilyMember, AccountSession


class PatientProfileView(PrivateView):
    authentication_classes = [PatientAuthentication]
    permission_classes = [IsAuthenticated]


class ProfilePhotoView(PatientProfileView):
    parser_classes = [MultiPartParser, FormParser]

    def get(self, request):
        data = PatientHealthProfile.objects.filter(patient=request.user).values_list('profile_photo', flat=True).first()
        return Response({'photo': base64.b64encode(data).decode('ascii') if data else None})

    def post(self, request):
        upload = request.FILES.get('photo')
        if not upload or upload.size > 2 * 1024 * 1024:
            raise ValidationError({'photo': 'Choose an image smaller than 2 MB.'})
        try:
            with Image.open(upload) as image:
                if image.format not in ('JPEG', 'PNG', 'WEBP') or image.width * image.height > 12000000:
                    raise ValueError('Unsupported image')
                image = ImageOps.exif_transpose(image).convert('RGB')
                image = ImageOps.fit(image, (384, 384))
                output = BytesIO()
                image.save(output, format='JPEG', quality=85)
                data = output.getvalue()
        except (UnidentifiedImageError, OSError, ValueError, Image.DecompressionBombError):
            raise ValidationError({'photo': 'Choose a valid JPEG, PNG or WebP image.'}) from None
        with transaction.atomic():
            user = get_user_model().objects.select_for_update().get(pk=request.user.pk)
            profile, _ = PatientHealthProfile.objects.get_or_create(patient=user)
            profile.profile_photo = data
            profile.save(update_fields=['profile_photo', 'updated_at'])
        return Response({'photo': base64.b64encode(data).decode('ascii')})

    def delete(self, request):
        PatientHealthProfile.objects.filter(patient=request.user).update(profile_photo=None)
        return Response(status=204)


class FamilySerializer(serializers.ModelSerializer):
    class Meta:
        model = FamilyMember
        fields = ('id', 'full_name', 'relationship', 'date_of_birth', 'height_cm', 'weight_kg',
                  'phone_number', 'emergency_contact', 'linked')
        read_only_fields = ('id', 'linked')

    linked = serializers.SerializerMethodField()

    def get_linked(self, obj):
        return obj.patient_id is not None

    def validate_phone_number(self, value):
        return clean_phone(value)

    def validate_date_of_birth(self, value):
        if value and value > timezone.localdate():
            raise ValidationError('Date of birth cannot be in the future.')
        return value


def clean_phone(value):
    """Accept local or international numbers: digits with an optional leading +."""
    value = (value or '').strip()
    if not value:
        return ''
    compacted = re.sub(r'[\s().-]', '', value)
    if not re.fullmatch(r'\+?\d{5,15}', compacted):
        raise ValidationError('Enter a valid phone number, for example 01712345678 or +8801712345678.')
    return compacted


def require_owner(request):
    if getattr(request.auth, 'parent_session_id', None):
        raise PermissionDenied('Switch to your main profile to manage family members or account security.')


def sync_family_identity(member):
    """Copy owner-approved profile details to the isolated patient identity."""
    if not member.patient_id:
        user = get_user_model()(username='family_' + uuid.uuid4().hex)
        user.set_unusable_password()
        user.save()
        member.patient = user
        member.save(update_fields=['patient'])
    user = member.patient
    # Django's first/last name fields each support up to 150 characters.
    user.first_name, user.last_name = member.full_name, ''
    user.save(update_fields=['first_name', 'last_name'])
    PatientHealthProfile.objects.update_or_create(patient=user, defaults={
        'date_of_birth': member.date_of_birth, 'height_cm': member.height_cm,
        'weight_kg': member.weight_kg,
    })
    return user


def owner_session(request):
    """The account holder's session, whether the request uses it or a family profile under it."""
    return request.auth.parent_session if getattr(request.auth, 'parent_session_id', None) else request.auth


class FamilySwitchView(PatientProfileView):
    """Switch to a family profile — also directly from another family profile (profile mode)."""

    @transaction.atomic
    def post(self, request, member_id):
        parent = owner_session(request)
        member = get_object_or_404(FamilyMember.objects.select_for_update(), pk=member_id, owner=parent.user)
        user = sync_family_identity(member) if not member.patient_id else member.patient
        if not user.is_active or user.is_staff or user.is_superuser:
            raise PermissionDenied('This family profile is unavailable.')
        # Only one active dependent session per owner session.
        AccountSession.objects.filter(parent_session=parent).delete()
        result = issue_session(user, parent_session=parent)
        result['display_name'] = user.get_full_name() or member.full_name
        result['member_id'] = member.pk
        result['relationship'] = member.relationship
        return Response(result)


class ProfileModeView(PatientProfileView):
    """GET /api/patient/profiles/ — the main profile and every family profile, for the profile switcher."""

    def get(self, request):
        parent = owner_session(request)
        owner = parent.user
        active = 'main'
        if request.auth.parent_session_id:
            current = FamilyMember.objects.filter(owner=owner, patient=request.user).first()
            active = current.pk if current else 'main'
        members = []
        for m in FamilyMember.objects.filter(owner=owner).order_by('id'):
            age = None
            if m.date_of_birth:
                today = timezone.localdate()
                age = today.year - m.date_of_birth.year - (
                    (today.month, today.day) < (m.date_of_birth.month, m.date_of_birth.day))
            members.append({'id': m.pk, 'full_name': m.full_name, 'relationship': m.relationship, 'age': age})
        return Response({
            'active': active,
            'main': {'name': owner.get_full_name().strip() or owner.get_username(), 'username': owner.get_username()},
            'members': members,
        })


class FamilyReturnView(PatientProfileView):
    def post(self, request):
        if not request.auth.parent_session_id:
            raise ValidationError({'detail': 'You are already using your main profile.'})
        request.auth.delete()
        return Response(status=204)


class FamilyView(PatientProfileView):
    """Family Care Hub list. Works from the main profile and from any family
    profile (profile mode): it always lists the account holder's family."""

    def get(self, request):
        owner = owner_session(request).user
        members = list(FamilyMember.objects.filter(owner=owner))
        rows = FamilySerializer(members, many=True).data
        for row, member in zip(rows, members):
            row['active'] = member.patient_id is not None and member.patient_id == request.user.pk
        return Response({'results': rows, 'viewing_as_family': bool(request.auth.parent_session_id)})

    @transaction.atomic
    def post(self, request):
        owner = owner_session(request).user
        get_user_model().objects.select_for_update().get(pk=owner.pk)
        if FamilyMember.objects.filter(owner=owner).count() >= 20:
            raise ValidationError({'detail': 'You can store up to 20 family profiles.'})
        serializer = FamilySerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        serializer.save(owner=owner)
        return Response(serializer.data, status=201)


class FamilyDetailView(PatientProfileView):
    @transaction.atomic
    def patch(self, request, member_id):
        owner = owner_session(request).user
        member = get_object_or_404(FamilyMember.objects.select_for_update(), pk=member_id, owner=owner)
        serializer = FamilySerializer(member, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        if member.patient_id:
            sync_family_identity(member)
        return Response(serializer.data)

    @transaction.atomic
    def delete(self, request, member_id):
        owner = owner_session(request).user
        member = get_object_or_404(FamilyMember.objects.select_for_update(), pk=member_id, owner=owner)
        if member.patient_id:
            raise ValidationError({"detail": "This profile has a patient identity. Contact support to remove it without losing medical records."})
        member.delete()
        return Response(status=204)


class AppointmentHistoryView(PatientProfileView):
    def get(self, request):
        from doctors.models import Appointment
        rows = list(Appointment.objects.filter(patient=request.user).select_related('doctor', 'slot__doctor')
                    .order_by('-created_at', '-pk')[:100])
        from portal.services import latest_replies
        replies = latest_replies('appointment', [row.pk for row in rows])  # one query for all rows
        return Response({'results': [{'id': row.pk, 'doctor': (row.doctor or row.slot.doctor).full_name,
            'status': row.status, 'created_at': row.created_at.isoformat(),
            'day_of_week': (row.patient_card or {}).get('day_of_week') or row.slot.day_of_week,
            'time': row.slot.start_time.strftime('%H:%M:%S'),
            'consultation_type': row.slot.consultation_type,
            'doctor_photo': (row.doctor or row.slot.doctor).photo_url,
            'specialty': (row.doctor or row.slot.doctor).specialty,
            'hospital': (row.doctor or row.slot.doctor).hospital,
            **replies[row.pk],
            'patient_card': row.patient_card} for row in rows]})


class PrescriptionHistoryView(PatientProfileView):
    def get(self, request):
        from medication.models import Prescription, Medicine, MedicalDocument
        from django.db.models import Prefetch, OuterRef, Subquery
        rows = Prescription.objects.filter(patient=request.user).annotate(document_id=Subquery(
            MedicalDocument.objects.filter(patient=request.user, prescription_id=OuterRef('pk')).values('pk')[:1])).prefetch_related(Prefetch('medicines',
            queryset=Medicine.objects.filter(patient=request.user).only('prescription_id', 'name', 'strength'))).order_by('-created_at', '-pk')
        rows = list(rows)
        from portal.services import latest_replies
        replies = latest_replies('prescription', [row.pk for row in rows])
        return Response({'results': [{'id': row.pk, 'filename': row.original_filename,
            'status': row.get_status_display(), 'created_at': row.created_at.isoformat(),
            'document_id': row.document_id,
            **replies[row.pk],
            'medicines': [{'name': m.name, 'strength': m.strength} for m in row.medicines.all()]} for row in rows]})


class PasswordSerializer(serializers.Serializer):
    current_password = serializers.CharField(write_only=True, trim_whitespace=False, max_length=128)
    password = serializers.CharField(write_only=True, trim_whitespace=False, max_length=128)
    confirm_password = serializers.CharField(write_only=True, trim_whitespace=False, max_length=128)


class PasswordChangeView(PatientProfileView):
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = 'account_recover'
    @transaction.atomic
    def post(self, request):
        require_owner(request)
        serializer = PasswordSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        user = get_user_model().objects.select_for_update().get(pk=request.user.pk)
        if not user.check_password(data['current_password']):
            raise ValidationError({'current_password': 'Current password is incorrect.'})
        if data['password'] != data['confirm_password']:
            raise ValidationError({'confirm_password': 'Passwords do not match.'})
        check_password_rules(data['password'], user)
        user.set_password(data['password'])
        user.save(update_fields=['password'])
        AccountSession.objects.filter(user=user).delete()
        return Response(status=204)


class EmergencyContactsView(PatientProfileView):
    """GET /api/patient/emergency-contacts/ — 999 plus family numbers for the emergency screen.

    Works on the main profile and on a family profile (then the account holder
    and the other family members are listed).
    """

    def get(self, request):
        user = request.user
        managed = FamilyMember.objects.filter(patient=user).select_related('owner').first()
        owner = managed.owner if managed is not None else user
        contacts = []
        if managed is not None:
            phone = PatientHealthProfile.objects.filter(patient=owner).values_list('phone_number', flat=True).first()
            if phone:
                contacts.append({'id': f'owner-{owner.pk}', 'name': owner.get_full_name().strip() or owner.get_username(),
                                 'relationship': 'Account holder', 'phone': phone})
        rows = (FamilyMember.objects.filter(owner=owner, emergency_contact=True).exclude(phone_number='')
                .exclude(patient=user).order_by('id'))
        contacts += [{'id': f'family-{m.pk}', 'name': m.full_name, 'relationship': m.relationship,
                      'phone': m.phone_number} for m in rows]
        return Response({'emergency_number': '999', 'contacts': contacts})
