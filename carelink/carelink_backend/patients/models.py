from decimal import Decimal

from django.conf import settings
from django.core.validators import MinValueValidator, MaxValueValidator
from django.db import models
from django.utils import timezone


class PatientHealthProfile(models.Model):
    patient = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE,
                                  related_name='health_profile')
    date_of_birth = models.DateField(null=True, blank=True)
    height_cm = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True,
        validators=[MinValueValidator(Decimal('20')), MaxValueValidator(Decimal('300'))])
    weight_kg = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True,
        validators=[MinValueValidator(Decimal('0.5')), MaxValueValidator(Decimal('700'))])
    phone_number = models.CharField(max_length=20, blank=True)
    gender = models.CharField(max_length=24, blank=True)
    blood_group = models.CharField(max_length=8, blank=True)
    consent_at = models.DateTimeField(null=True, blank=True)
    recovery_digest = models.CharField(max_length=64, blank=True, editable=False)
    profile_photo = models.BinaryField(null=True, blank=True, editable=False)
    updated_at = models.DateTimeField(auto_now=True)

    @property
    def age(self):
        if self.date_of_birth is None:
            return None
        today = timezone.localdate()
        dob = self.date_of_birth
        return today.year - dob.year - ((today.month, today.day) < (dob.month, dob.day))

    @property
    def bmi(self):
        if not self.height_cm or self.weight_kg is None:
            return None
        return (self.weight_kg / (self.height_cm / Decimal('100')) ** 2).quantize(Decimal('0.1'))

    def __str__(self):
        return f'Health profile: {self.patient_id}'


class AccountSession(models.Model):
    token_digest = models.CharField(max_length=64, primary_key=True, editable=False)
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='carelink_sessions')
    parent_session = models.ForeignKey("self", null=True, blank=True, on_delete=models.CASCADE, related_name="dependent_sessions")
    password_fingerprint = models.CharField(max_length=64, editable=False)
    role = models.CharField(max_length=8, choices=[('patient', 'Patient'), ('admin', 'Admin')])
    created_at = models.DateTimeField(auto_now_add=True)
    expires_at = models.DateTimeField(db_index=True)


class ReportDownloadTicket(models.Model):
    token_digest = models.CharField(max_length=64, primary_key=True, editable=False)
    session = models.ForeignKey(AccountSession, on_delete=models.CASCADE)
    booking_id = models.PositiveBigIntegerField()
    expires_at = models.DateTimeField(db_index=True)


class FamilyMember(models.Model):
    owner = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='family_members')
    patient = models.OneToOneField(settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.PROTECT, related_name="managed_family_profile")
    full_name = models.CharField(max_length=150)
    relationship = models.CharField(max_length=40)
    date_of_birth = models.DateField(null=True, blank=True)
    height_cm = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True,
        validators=[MinValueValidator(Decimal('20')), MaxValueValidator(Decimal('300'))])
    weight_kg = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True,
        validators=[MinValueValidator(Decimal('0.5')), MaxValueValidator(Decimal('700'))])
    # Shown with 999 on the emergency screen; the patient can call it in one tap.
    phone_number = models.CharField(max_length=20, blank=True)
    emergency_contact = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['id']
