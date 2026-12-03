from django.utils import timezone
from rest_framework import serializers
from .models import PatientHealthProfile


class PatientHealthProfileSerializer(serializers.ModelSerializer):
    class Meta:
        model = PatientHealthProfile
        fields = ('date_of_birth', 'height_cm', 'weight_kg', 'phone_number', 'gender', 'blood_group')

    def validate_phone_number(self, value):
        import re
        if value and not re.fullmatch(r'\+[1-9]\d{7,14}', value):
            raise serializers.ValidationError('Use an international phone number, such as +880...')
        return value

    def validate_gender(self, value):
        if value not in ('', 'Female', 'Male', 'Other', 'Prefer not to say'):
            raise serializers.ValidationError('Select a valid gender.')
        return value

    def validate_blood_group(self, value):
        if value not in ('', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-', 'Unknown'):
            raise serializers.ValidationError('Select a valid blood group.')
        return value

    def validate_date_of_birth(self, value):
        if value is not None and value > timezone.localdate():
            raise serializers.ValidationError('Date of birth cannot be in the future.')
        return value
