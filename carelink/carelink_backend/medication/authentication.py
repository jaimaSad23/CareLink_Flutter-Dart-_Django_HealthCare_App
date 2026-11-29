from django.conf import settings
from django.contrib.auth import get_user_model
from rest_framework.authentication import BaseAuthentication
from rest_framework.exceptions import APIException, PermissionDenied


class PatientUnavailable(APIException):
    status_code = 503
    default_detail = "An active non-admin patient with ID 1 is required."


class FixedPatientAuthentication(BaseAuthentication):
    """Local demonstration only, consistent with the existing AI assistant."""
    def authenticate(self, request):
        if not settings.DEBUG:
            raise PermissionDenied("Fixed-patient medication is for local development only.")
        patient = get_user_model().objects.filter(pk=1, is_active=True,
            is_staff=False, is_superuser=False).first()
        if patient is None:
            raise PatientUnavailable()
        return patient, None
