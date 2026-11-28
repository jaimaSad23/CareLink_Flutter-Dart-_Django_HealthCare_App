from rest_framework import serializers
from .models import Doctor, DoctorSlot, Appointment


class DoctorSerializer(serializers.ModelSerializer):
    class Meta:
        model = Doctor
        fields = [
            'id', 'full_name', 'specialty', 'qualifications',
            'hospital', 'experience_years', 'consultation_fee',
            'about', 'photo_url', 'is_active', 'rating', 'rating_count',
        ]


class DoctorSlotSerializer(serializers.ModelSerializer):
    doctor_id = serializers.IntegerField(read_only=True)

    class Meta:
        model = DoctorSlot
        fields = [
            'id', 'doctor_id', 'day_of_week', 'start_time',
            'end_time', 'consultation_type',
        ]


# Left only for legacy references. The no-login booking endpoint uses
# AppointmentConfirmView rather than AppointmentCreateSerializer.
class AppointmentCreateSerializer(serializers.ModelSerializer):
    class Meta:
        model = Appointment
        fields = ['id', 'slot', 'status', 'patient_note', 'created_at']
        read_only_fields = ['id', 'status', 'created_at']
