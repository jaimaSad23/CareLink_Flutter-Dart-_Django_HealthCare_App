"""Keep routing identifiers out of patient-facing conversation text."""
import re
from doctors.models import Doctor, DoctorSlot


def friendly_text(text):
    match = re.fullmatch(r'(doctor|slot)\s+id\s+(\d+)', str(text).strip(), re.I)
    if not match:
        return text
    kind, raw = match.groups()
    if len(raw) > 18:
        return 'Doctor selection' if kind.lower() == 'doctor' else 'Schedule selection'
    if kind.lower() == 'doctor':
        return Doctor.objects.filter(pk=int(raw)).values_list('full_name', flat=True).first() or 'Doctor selection'
    slot = DoctorSlot.objects.filter(pk=int(raw)).first()
    if not slot:
        return 'Schedule selection'
    mode = 'Video' if slot.consultation_type == 'video' else 'In person'
    return f'{slot.day_of_week}, {slot.start_time:%H:%M} • {mode}'
