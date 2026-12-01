from django.contrib.auth import get_user_model
from django.db import transaction
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from medication.authentication import FixedPatientAuthentication
from patients.models import PatientHealthProfile
from patients.serializers import PatientHealthProfileSerializer


class PatientAccountView(APIView):
    authentication_classes = [FixedPatientAuthentication]
    permission_classes = [IsAuthenticated]

    def _response(self, patient, profile):
        return Response({
            'id': patient.pk,
            'display_name': patient.get_full_name().strip() or patient.get_username(),
            'username': patient.get_username(),
            'date_joined': patient.date_joined.isoformat() if patient.date_joined else None,
            'is_active': patient.is_active,
            'date_of_birth': profile.date_of_birth.isoformat() if profile.date_of_birth else None,
            'height_cm': profile.height_cm,
            'weight_kg': profile.weight_kg,
            'age': profile.age,
            'bmi': profile.bmi,
        })

    def get(self, request):
        profile = PatientHealthProfile.objects.filter(patient=request.user).first()
        return self._response(request.user, profile or PatientHealthProfile(patient=request.user))

    @transaction.atomic
    def patch(self, request):
        # Serialize updates for the current patient, including the first profile creation.
        get_user_model().objects.select_for_update().get(pk=request.user.pk)
        profile, _ = PatientHealthProfile.objects.get_or_create(patient=request.user)
        serializer = PatientHealthProfileSerializer(profile, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return self._response(request.user, profile)

    def finalize_response(self, request, response, *args, **kwargs):
        response = super().finalize_response(request, response, *args, **kwargs)
        response['Cache-Control'] = 'private, no-store'
        return response
