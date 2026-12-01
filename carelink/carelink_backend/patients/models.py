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
