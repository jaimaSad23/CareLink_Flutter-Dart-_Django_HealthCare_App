
from rest_framework import generics
from .models import Doctor
from .serializers import DoctorSerializer
from django.utils import timezone
from .models import DoctorSlot
from .serializers import DoctorSlotSerializer
from django.db import transaction
from django.utils import timezone
from rest_framework.permissions import IsAuthenticated
from rest_framework.exceptions import ValidationError

from .models import DoctorSlot, Appointment
from .serializers import AppointmentCreateSerializer


# API 1: Get all active doctors
class DoctorListAPIView(generics.ListAPIView):

    queryset = Doctor.objects.filter(
        is_active=True
    ).order_by("id")

    serializer_class = DoctorSerializer


# API 2: Get one doctor's profile
class DoctorDetailAPIView(generics.RetrieveAPIView):

    queryset = Doctor.objects.filter(
        is_active=True
    )

    serializer_class = DoctorSerializer

class DoctorSlotListAPIView(generics.ListAPIView):

    serializer_class = DoctorSlotSerializer

    def get_queryset(self):
        doctor_id = self.kwargs["pk"]

        return DoctorSlot.objects.filter(
            doctor_id=doctor_id,
            doctor__is_active=True,
            date__gte=timezone.localdate()
        ).exclude(
            appointments__status__in=["pending", "confirmed"]
        ).order_by("date", "start_time")
    

class AppointmentCreateAPIView(generics.CreateAPIView):

    queryset = Appointment.objects.all()
    serializer_class = AppointmentCreateSerializer
    permission_classes = [IsAuthenticated]

    def perform_create(self, serializer):

        selected_slot = serializer.validated_data["slot"]

        with transaction.atomic():

            slot = DoctorSlot.objects.select_for_update().select_related(
                "doctor"
            ).get(pk=selected_slot.pk)

            if not slot.doctor.is_active:
                raise ValidationError({
                    "slot": "This doctor is unavailable."
                })

            if slot.date < timezone.localdate():
                raise ValidationError({
                    "slot": "You cannot book a past date."
                })

            already_booked = Appointment.objects.filter(
                slot=slot,
                status__in=["pending", "confirmed"]
            ).exists()

            if already_booked:
                raise ValidationError({
                    "slot": "This appointment slot is already booked."
                })

            serializer.save(
                patient=self.request.user,
                slot=slot
            )