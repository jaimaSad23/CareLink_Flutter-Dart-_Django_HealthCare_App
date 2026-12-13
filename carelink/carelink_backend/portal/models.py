"""Replies that the admin portal sends back to patients.

Every status change or message an administrator makes on a patient request
(appointment, lab booking, medicine order or prescription) is stored here and
shown in the patient's app: in notifications and on the matching request card.
"""
from django.conf import settings
from django.db import models


class RequestUpdate(models.Model):
    class Kind(models.TextChoices):
        APPOINTMENT = 'appointment', 'Doctor appointment'
        LAB = 'lab', 'Lab booking'
        ORDER = 'order', 'Medicine order'
        PRESCRIPTION = 'prescription', 'Prescription review'

    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE,
                                related_name='request_updates')
    kind = models.CharField(max_length=16, choices=Kind.choices)
    reference = models.PositiveBigIntegerField(help_text='ID of the appointment, booking, order or prescription.')
    status = models.CharField(max_length=20, blank=True, help_text='Request status after this update.')
    message = models.TextField(blank=True, max_length=1000)
    meeting_link = models.URLField(blank=True, max_length=500)
    created_by = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True,
                                   related_name='+')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at', '-pk']
        indexes = [models.Index(fields=['kind', 'reference'], name='portal_update_ref_idx')]

    def __str__(self):
        return f'{self.get_kind_display()} #{self.reference}: {self.status or "message"}'
