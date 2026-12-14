"""Keep routing identifiers out of patient-facing conversation text."""
import re
from doctors.models import Doctor, DoctorSlot
from labs.models import LabTest, LabOffering, LabWeeklySlot


def friendly_text(text):
    checkout = re.fullmatch(r'checkout payment [0-9a-f-]{36} (pay_later|bkash|nagad|rocket|card)', str(text).strip(), re.I)
    if checkout:
        return 'Confirm checkout: ' + {'pay_later': 'Pay at consultation', 'bkash': 'bKash', 'nagad': 'Nagad', 'rocket': 'Rocket', 'card': 'Card'}[checkout[1].lower()]
    lab = re.fullmatch(r'(add test|lab center|lab slot)\s+id\s+(\d{1,18})', str(text).strip(), re.I)
    if lab:
        kind, raw = lab.groups()
        if kind.lower() == 'add test':
            name = LabTest.objects.filter(pk=int(raw)).values_list('name', flat=True).first()
            return f'Add {name}' if name else 'Lab test selection'
        if kind.lower() == 'lab center':
            return LabOffering.objects.filter(pk=int(raw)).values_list('center__name', flat=True).first() or 'Diagnostic center selection'
        slot = LabWeeklySlot.objects.filter(pk=int(raw)).first()
        return f'{slot.get_day_of_week_display()} at {slot.start_time:%I:%M %p}' if slot else 'Lab schedule selection'
    if str(text).strip().lower() in ('lab collection center', 'lab collection home'):
        return 'Visit diagnostic center' if str(text).strip().lower().endswith('center') else 'Home collection'
    match = re.fullmatch(r'(doctor|slot|book slot)\s+id\s+(\d+)', str(text).strip(), re.I)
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
    return f'{slot.day_of_week}, {slot.start_time:%I:%M %p} • {mode}'
