
from rest_framework import serializers
from .models import Doctor, DoctorSlot, Appointment


# API 1: Doctor information
class DoctorSerializer(serializers.ModelSerializer):

    class Meta:
        model = Doctor

        fields = [
            "id",
            "full_name",
            "specialty",
            "qualifications",
            "hospital",
            "experience_years",
            "consultation_fee",
            "about",
            "photo_url",
            "is_active",
        ]


# API 2: Doctor available appointment slots
class DoctorSlotSerializer(serializers.ModelSerializer):

    doctor_id = serializers.IntegerField(read_only=True)

    class Meta:
        model = DoctorSlot

        fields = [
            "id",
            "doctor_id",
            "date",
            "start_time",
            "consultation_type",
        ]


class AppointmentCreateSerializer(serializers.ModelSerializer):

    class Meta:
        model = Appointment

        fields = [
            "id",
            "slot",
            "status",
            "patient_note",
            "created_at",
        ]

        read_only_fields = [
            "id",
            "status",
            "created_at",
        ]