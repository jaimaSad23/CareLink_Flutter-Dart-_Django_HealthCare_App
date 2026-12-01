from django.utils import timezone
from rest_framework import serializers
from .models import PatientHealthProfile


class PatientHealthProfileSerializer(serializers.ModelSerializer):
    class Meta:
        model = PatientHealthProfile
        fields = ('date_of_birth', 'height_cm', 'weight_kg')

    def validate_date_of_birth(self, value):
        if value is not None and value > timezone.localdate():
            raise serializers.ValidationError('Date of birth cannot be in the future.')
        return value
