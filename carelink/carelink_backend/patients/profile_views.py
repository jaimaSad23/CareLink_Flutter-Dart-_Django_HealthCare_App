"""Authenticated profile hub: private photo, family notes, histories and password change."""
import base64
from io import BytesIO
from PIL import Image, ImageOps, UnidentifiedImageError
from django.contrib.auth import get_user_model
from django.db import transaction
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import serializers
from rest_framework.exceptions import ValidationError
from rest_framework.parsers import MultiPartParser, FormParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from .auth_views import PrivateView, check_password_rules
from .authentication import PatientAuthentication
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
        fields = ('id', 'full_name', 'relationship', 'date_of_birth', 'height_cm', 'weight_kg')
        read_only_fields = ('id',)

    def validate_date_of_birth(self, value):
        if value and value > timezone.localdate():
            raise ValidationError('Date of birth cannot be in the future.')
        return value


class FamilyView(PatientProfileView):
    def get(self, request):
        return Response({'results': FamilySerializer(FamilyMember.objects.filter(owner=request.user), many=True).data})

    @transaction.atomic
    def post(self, request):
        get_user_model().objects.select_for_update().get(pk=request.user.pk)
        if FamilyMember.objects.filter(owner=request.user).count() >= 20:
            raise ValidationError({'detail': 'You can store up to 20 family profiles.'})
        serializer = FamilySerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        serializer.save(owner=request.user)
        return Response(serializer.data, status=201)


class FamilyDetailView(PatientProfileView):
    def patch(self, request, member_id):
        member = get_object_or_404(FamilyMember, pk=member_id, owner=request.user)
        serializer = FamilySerializer(member, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(serializer.data)

    def delete(self, request, member_id):
        get_object_or_404(FamilyMember, pk=member_id, owner=request.user).delete()
        return Response(status=204)


class AppointmentHistoryView(PatientProfileView):
    def get(self, request):
        from doctors.models import Appointment
        rows = Appointment.objects.filter(patient=request.user).select_related('doctor', 'slot__doctor').order_by('-created_at', '-pk')[:100]
        from portal.services import latest_reply
        return Response({'results': [{'id': row.pk, 'doctor': (row.doctor or row.slot.doctor).full_name,
            'status': row.status, 'created_at': row.created_at.isoformat(),
            'day_of_week': (row.patient_card or {}).get('day_of_week') or row.slot.day_of_week,
            'time': row.slot.start_time.strftime('%H:%M:%S'),
            'consultation_type': row.slot.consultation_type,
            'doctor_photo': (row.doctor or row.slot.doctor).photo_url,
            'specialty': (row.doctor or row.slot.doctor).specialty,
            'hospital': (row.doctor or row.slot.doctor).hospital,
            **latest_reply('appointment', row.pk),
            'patient_card': row.patient_card} for row in rows]})


class PrescriptionHistoryView(PatientProfileView):
    def get(self, request):
        from medication.models import Prescription, Medicine
        from django.db.models import Prefetch
        rows = Prescription.objects.filter(patient=request.user).prefetch_related(Prefetch('medicines',
            queryset=Medicine.objects.filter(patient=request.user).only('prescription_id', 'name', 'strength'))).order_by('-created_at', '-pk')[:100]
        from portal.services import latest_reply
        return Response({'results': [{'id': row.pk, 'filename': row.original_filename,
            'status': row.get_status_display(), 'created_at': row.created_at.isoformat(),
            **latest_reply('prescription', row.pk),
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
