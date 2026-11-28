
from django.db import models
from django.db.models import Q
from django.conf import settings


# ==========================================
# TABLE 1: doctor
# ==========================================

class Doctor(models.Model):

    full_name = models.CharField(max_length=150)
    specialty = models.CharField(max_length=100)
    qualifications = models.CharField(max_length=250)
    hospital = models.CharField(max_length=200)

    experience_years = models.PositiveIntegerField(default=0)

    consultation_fee = models.DecimalField(
        max_digits=8,
        decimal_places=2
    )

    about = models.TextField(blank=True)
    photo_url = models.URLField(blank=True, null=True)
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = "doctor"

    def __str__(self):
        return self.full_name


# ==========================================
# TABLE 2: doctor_slot
# ==========================================

class DoctorSlot(models.Model):

    CONSULTATION_TYPES = [
        ("video", "Video Call"),
        ("physical", "Physical Visit"),
    ]

    doctor = models.ForeignKey(
        Doctor,
        on_delete=models.CASCADE,
        related_name="slots"
    )

    date = models.DateField()
    start_time = models.TimeField()

    consultation_type = models.CharField(
        max_length=20,
        choices=CONSULTATION_TYPES
    )

    class Meta:
        db_table = "doctor_slot"
        ordering = ["date", "start_time"]

        constraints = [
            models.UniqueConstraint(
                fields=["doctor", "date", "start_time"],
                name="unique_doctor_slot"
            )
        ]

    def __str__(self):
        return f"{self.doctor} - {self.date} - {self.start_time}"


# ==========================================
# TABLE 3: doctor_appointment
# ==========================================

class Appointment(models.Model):

    STATUS_CHOICES = [
        ("pending", "Pending"),
        ("confirmed", "Confirmed"),
        ("declined", "Declined"),
        ("completed", "Completed"),
        ("cancelled", "Cancelled"),
    ]

    patient = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="appointments"
    )

    slot = models.ForeignKey(
        DoctorSlot,
        on_delete=models.PROTECT,
        related_name="appointments"
    )

    status = models.CharField(
        max_length=20,
        choices=STATUS_CHOICES,
        default="pending"
    )

    patient_note = models.TextField(blank=True)

    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "doctor_appointment"

        constraints = [
            models.UniqueConstraint(
                fields=["slot"],
                condition=Q(
                    status__in=["pending", "confirmed"]
                ),
                name="unique_active_booking_per_slot"
            )
        ]

    def __str__(self):
        return f"{self.patient} - {self.slot} - {self.status}"
