from django.conf import settings
from django.db import models
from django.db.models import Q


class Doctor(models.Model):
    full_name = models.CharField(max_length=150)
    specialty = models.CharField(max_length=100)
    qualifications = models.CharField(max_length=250)
    hospital = models.CharField(max_length=200)
    experience_years = models.PositiveIntegerField(default=0)
    consultation_fee = models.DecimalField(max_digits=8, decimal_places=2)
    about = models.TextField(blank=True)
    photo_url = models.URLField(blank=True, null=True)
    is_active = models.BooleanField(default=True)
    rating = models.DecimalField(max_digits=2, decimal_places=1, null=True, blank=True)
    rating_count = models.PositiveIntegerField(default=0)

    class Meta:
        db_table = 'doctor'

    def __str__(self):
        return self.full_name


class DoctorSlot(models.Model):
    WEEKDAY_CHOICES = [
        ('Monday', 'Monday'), ('Tuesday', 'Tuesday'),
        ('Wednesday', 'Wednesday'), ('Thursday', 'Thursday'),
        ('Friday', 'Friday'), ('Saturday', 'Saturday'),
        ('Sunday', 'Sunday'),
    ]
    CONSULTATION_TYPES = [
        ('video', 'Video Call'), ('physical', 'Physical Visit'),
    ]

    doctor = models.ForeignKey(Doctor, on_delete=models.CASCADE, related_name='slots')
    day_of_week = models.CharField(max_length=9, choices=WEEKDAY_CHOICES)
    start_time = models.TimeField()
    end_time = models.TimeField(null=True, blank=True)
    consultation_type = models.CharField(max_length=20, choices=CONSULTATION_TYPES)

    class Meta:
        db_table = 'doctor_slot'
        ordering = ['start_time']
        constraints = [
            models.UniqueConstraint(
                fields=['doctor', 'day_of_week', 'start_time', 'consultation_type'],
                name='unique_doctor_weekly_slot',
            )
        ]

    def __str__(self):
        return f'{self.doctor} - {self.day_of_week} {self.start_time}'


class Appointment(models.Model):
    STATUS_CHOICES = [
        ('pending', 'Pending'), ('confirmed', 'Confirmed'),
        ('declined', 'Declined'), ('completed', 'Completed'),
        ('cancelled', 'Cancelled'),
    ]

    # IMPORTANT: Verify the physical Supabase PK is `appointment_id` before use.
    id = models.BigAutoField(primary_key=True, db_column='appointment_id')
    patient = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.PROTECT,
        related_name='appointments',
    )
    doctor = models.ForeignKey(
        Doctor, on_delete=models.PROTECT,
        related_name='appointments', null=True, blank=True,
    )
    slot = models.ForeignKey(
        DoctorSlot, on_delete=models.PROTECT,
        related_name='appointments',
    )
    patient_note = models.TextField(blank=True)
    patient_card = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='pending')

    class Meta:
        db_table = 'doctor_appointment'
        constraints = [
            models.UniqueConstraint(
                fields=['slot'],
                condition=Q(status__in=['pending', 'confirmed']),
                name='unique_active_booking_per_slot',
            )
        ]

    @property
    def appointment_id(self):
        return self.pk

    def __str__(self):
        return f'{self.patient} - {self.slot} - {self.status}'
