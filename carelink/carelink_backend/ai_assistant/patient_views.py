from django.contrib.auth import get_user_model
from django.db import transaction
from rest_framework import serializers
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from patients.authentication import PatientAuthentication
from patients.models import PatientHealthProfile
from patients.serializers import PatientHealthProfileSerializer


class PatientAccountView(APIView):
    authentication_classes = [PatientAuthentication]
    permission_classes = [IsAuthenticated]

    def _response(self, patient, profile):
        return Response({
            'id': patient.pk,
            'display_name': patient.get_full_name().strip() or patient.get_username(),
            'username': patient.get_username(),
            'email': patient.email,
            'phone_number': profile.phone_number,
            'gender': profile.gender,
            'blood_group': profile.blood_group,
            'date_joined': patient.date_joined.isoformat() if patient.date_joined else None,
            'is_active': patient.is_active,
            'date_of_birth': profile.date_of_birth.isoformat() if profile.date_of_birth else None,
            'height_cm': profile.height_cm,
            'weight_kg': profile.weight_kg,
            'age': profile.age,
            'bmi': profile.bmi,
        })

    def get(self, request):
        profile = PatientHealthProfile.objects.defer('profile_photo').filter(patient=request.user).first()
        return self._response(request.user, profile or PatientHealthProfile(patient=request.user))

    @transaction.atomic
    def patch(self, request):
        # Serialize updates for the current patient, including the first profile creation.
        patient = get_user_model().objects.select_for_update().get(pk=request.user.pk)
        profile, _ = PatientHealthProfile.objects.get_or_create(patient=request.user)
        serializer = PatientHealthProfileSerializer(profile, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        if 'full_name' in request.data:
            name = serializers.CharField(max_length=150).run_validation(request.data['full_name']).split(maxsplit=1)
            patient.first_name = name[0]
            patient.last_name = name[1] if len(name) > 1 else ''
        if 'email' in request.data:
            patient.email = serializers.EmailField(max_length=254).run_validation(request.data['email'])
        patient.save(update_fields=['first_name', 'last_name', 'email'])
        return self._response(patient, profile)

    def finalize_response(self, request, response, *args, **kwargs):
        response = super().finalize_response(request, response, *args, **kwargs)
        response['Cache-Control'] = 'private, no-store'
        return response
