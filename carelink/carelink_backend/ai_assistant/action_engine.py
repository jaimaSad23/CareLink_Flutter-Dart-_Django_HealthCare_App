import re
import uuid
from decimal import Decimal
from typing import Optional

from django.db import IntegrityError, transaction
from django.db.models import Q
from django.utils import timezone

from doctors.api.booking_views import ACTIVE_STATUSES, next_appointment_datetime
from doctors.models import Appointment, Doctor, DoctorSlot
from labs.cart_views import amount as lab_amount, availability as lab_availability
from labs.models import DiagnosticCenter, LabOffering, LabTest, LabWeeklySlot, LabCartItem
from labs.scheduling import DHAKA, resolve_weekly_slot, ScheduleConflict
from medicines.models import Medicine, MedicineCartItem
from payments.models import Payment
from payments.services import PaymentSelection, create_payment, payment_receipt

SPECIALTY_KEYWORDS = {
    'pulmonologist': ['pulmonologist', 'chest', 'pulmonary', 'asthma', 'cough', 'breathing', 'lungs'],
    'cardiologist': ['cardiologist', 'heart', 'cardio', 'chest pain', 'palpitation', 'pressure'],
    'gastroenterologist': ['gastroenterologist', 'stomach', 'digestive', 'acid reflux', 'gerd', 'abdomen'],
    'neurologist': ['neurologist', 'headache', 'migraine', 'dizziness', 'vertigo', 'nerve'],
    'ent': ['ent', 'throat', 'ear', 'nose', 'sinus'],
    'dermatologist': ['dermatologist', 'skin', 'rash', 'eczema', 'itching'],
    'orthopedic': ['orthopedic', 'bone', 'joint', 'back pain', 'knee pain'],
    'urologist': ['urologist', 'nephrologist', 'urine', 'kidney', 'uti'],
    'endocrinologist': ['endocrinologist', 'diabetes', 'thyroid', 'hormone'],
    'psychiatrist': ['psychiatrist', 'psychologist', 'anxiety', 'depression', 'panic'],
    'pediatrician': ['pediatrician', 'child', 'baby', 'infant'],
    'general physician': ['general physician', 'general', 'internal medicine', 'medicine'],
}

LAB_TEST_KEYWORDS = {
    'cbc': ['fever', 'infection', 'weakness', 'anaemia', 'anemia', 'cbc'],
    'blood glucose': ['diabetes', 'sugar', 'glucose'],
    'urine': ['urine', 'uti', 'burning urination'],
    'x-ray': ['fracture', 'xray', 'x-ray', 'chest pain', 'cough'],
    'ecg': ['heart', 'chest pain', 'palpitation', 'ecg'],
    'lft': ['liver', 'jaundice', 'lft'],
    'lipid': ['cholesterol', 'lipid'],
    'thyroid': ['thyroid', 'tsh'],
}

DOCTOR_RE = re.compile(r'(?:doctor|dr)\s*(?:#|id\s*)?(\d+)', re.I)
SLOT_RE = re.compile(r'(?:slot|schedule)\s*(?:#|id\s*)?(\d+)', re.I)
WEEKLY_RE = re.compile(r'(?:weekly|lab\s*slot|time)\s*(?:#|id\s*)?(\d+)', re.I)
TEST_RE = re.compile(r'(?:test|lab)\s*(?:#|id\s*)?(\d+)', re.I)


def _latest_model_message(session):
    return session.messages.filter(role='model').order_by('-created_at', '-id').first() if session else None


def _clean(s: str) -> str:
    return re.sub(r'\s+', ' ', (s or '')).strip()


def _parse_id(pattern, text):
    m = pattern.search(text or '')
    return int(m.group(1)) if m else None


def _specialty_slug(text: str) -> Optional[str]:
    lowered = (text or '').lower()
    for key, words in SPECIALTY_KEYWORDS.items():
        if any(w in lowered for w in words):
            return key
    return None


def _match_doctors(specialty_text: Optional[str], limit: int = 5):
    qs = Doctor.objects.filter(is_active=True)
    slug = _specialty_slug(specialty_text or '')
    if slug:
        words = SPECIALTY_KEYWORDS[slug]
        q = Q()
        for w in words:
            q |= Q(specialty__icontains=w)
            q |= Q(about__icontains=w)
        matched = list(qs.filter(q).order_by('-rating', '-rating_count', 'id')[:limit])
        if matched:
            return matched
    return list(qs.order_by('-rating', '-rating_count', 'id')[:limit])


def format_doctors(doctors):
    if not doctors:
        return 'No matching doctor was found in the current CareLink database.'
    lines = ['Top related doctors from your database:']
    for idx, d in enumerate(doctors, start=1):
        rating = d.rating if d.rating is not None else 'N/A'
        lines.append(
            f"{idx}. Doctor ID {d.id} — {d.full_name} | {d.specialty} | {d.hospital} | {d.experience_years} yrs | Rating {rating} ({d.rating_count}) | Fee ৳{d.consultation_fee}"
        )
    lines.append('To continue, reply with: "book doctor ID" or the doctor name.')
    return '\n'.join(lines)


def _matching_tests(text: str, limit: int = 5):
    lowered = (text or '').lower()
    names = []
    for test_key, words in LAB_TEST_KEYWORDS.items():
        if any(w in lowered for w in words):
            names.append(test_key)
    found = []
    seen = set()
    for name in names:
        qs = LabTest.objects.filter(active=True).filter(Q(name__icontains=name) | Q(code__icontains=name))[:3]
        for row in qs:
            if row.pk not in seen:
                seen.add(row.pk)
                found.append(row)
                if len(found) >= limit:
                    return found
    if not found:
        for row in LabTest.objects.filter(active=True).order_by('name')[:limit]:
            found.append(row)
    return found[:limit]


def format_tests(tests):
    if not tests:
        return ''
    lines = ['Suggested lab tests from your database:']
    for idx, t in enumerate(tests, start=1):
        extra = f' | Sample: {t.sample_type}' if t.sample_type else ''
        lines.append(f'{idx}. Test ID {t.id} — {t.name}{extra}')
    lines.append('To continue, reply with: "show centers for test ID" or the test name.')
    return '\n'.join(lines)


def enrich_result(result, query, session=None):
    reply = _clean(result.get('reply', ''))
    doctor_text = result.get('doctor_recommendation') or query or ''
    doctors = _match_doctors(doctor_text, limit=5)
    doctor_block = format_doctors(doctors) if doctors else ''
    tests = _matching_tests(query, limit=5)
    test_block = format_tests(tests)
    additions = [b for b in (doctor_block, test_block) if b]
    if additions:
        result['reply'] = reply + '\n\n' + '\n\n'.join(additions)
    return result


def _find_doctor(query):
    doctor_id = _parse_id(DOCTOR_RE, query)
    if doctor_id:
        return Doctor.objects.filter(pk=doctor_id, is_active=True).first()
    lowered = (query or '').lower()
    for d in Doctor.objects.filter(is_active=True).order_by('-rating', '-rating_count', 'id')[:50]:
        if d.full_name.lower() in lowered or lowered in d.full_name.lower():
            return d
    return None


def _format_slots(doctor):
    # Schedules are repeating weekdays (as stored in doctor_slot); booked ones are hidden.
    order = ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday')
    slots = sorted(
        DoctorSlot.objects.filter(doctor=doctor).exclude(
            appointments__status__in=ACTIVE_STATUSES).distinct(),
        key=lambda s: (order.index(s.day_of_week) if s.day_of_week in order else 9, s.start_time))
    if not slots:
        return None, f'Sorry, {doctor.full_name} currently has no schedule in the database.'
    lines = [f'Available schedules for Dr. {doctor.full_name}:']
    ids = []
    for slot in slots[:10]:
        end_part = f' - {slot.end_time.strftime("%I:%M %p")}' if slot.end_time else ''
        lines.append(
            f'Slot ID {slot.id} — {slot.day_of_week}, {slot.start_time.strftime("%I:%M %p")}{end_part} | {slot.consultation_type}'
        )
        ids.append(slot.id)
    lines.append(f'Consultation fee: ৳{doctor.consultation_fee}. Reply with "choose slot SLOT_ID" to continue.')
    return ids, '\n'.join(lines)


def _payment_prompt_for_slot(slot):
    doctor = slot.doctor
    return {
        'reply': (
            f'You selected Dr. {doctor.full_name} — Slot ID {slot.id}.\n'
            f'Day: every {slot.day_of_week}\n'
            f'Time: {slot.start_time.strftime("%I:%M %p")}\n'
            f'Consultation type: {slot.consultation_type}\n'
            f'Fee: ৳{doctor.consultation_fee}\n\n'
            'Payment options: pay later, bkash, nagad, rocket, or card.\n'
            'Reply with one of these exact styles:\n'
            f'• pay later for slot {slot.id}\n• bkash for slot {slot.id}\n• nagad for slot {slot.id}\n• rocket for slot {slot.id}\n• card for slot {slot.id}'
        ),
        'doctor_recommendation': doctor.specialty,
        'medicines': None,
    }


def _create_appointment(patient, slot, method, wallet_provider=''):
    if method != Payment.Method.PAY_LATER:
        from payments.services import DOCTOR_ONLINE_UNAVAILABLE
        return {'reply': DOCTOR_ONLINE_UNAVAILABLE, 'doctor_recommendation': slot.doctor.specialty, 'medicines': None}
    with transaction.atomic():
        slot = DoctorSlot.objects.select_for_update().select_related('doctor').get(pk=slot.pk)
        if Appointment.objects.filter(slot=slot, status__in=ACTIVE_STATUSES).exists():
            return {'reply': 'Sorry, this schedule has already been booked. Please choose another slot.', 'doctor_recommendation': slot.doctor.specialty, 'medicines': None}
        appointment_at = next_appointment_datetime(slot.day_of_week, slot.start_time)
        appointment = Appointment.objects.create(patient=patient, doctor=slot.doctor, slot=slot, patient_note='', status='pending')
        payment = create_payment(
            selection=PaymentSelection(checkout_id=uuid.uuid4(), method=method, wallet_provider=wallet_provider, expected_amount=slot.doctor.consultation_fee),
            patient=patient, source=Payment.Source.DOCTOR, reference=appointment.pk, amount=slot.doctor.consultation_fee,
        )
        patient_name = patient.get_full_name().strip() or patient.get_username()
        appointment.patient_card = {
            'appointment_id': appointment.pk,
            'patient_id': patient.pk,
            'patient_name': patient_name,
            'doctor_id': slot.doctor.pk,
            'doctor_name': slot.doctor.full_name,
            'specialty': slot.doctor.specialty,
            'hospital': slot.doctor.hospital,
            'slot_id': slot.pk,
            'day_of_week': slot.day_of_week,
            'appointment_date': appointment_at.date().isoformat(),
            'appointment_time': slot.start_time.strftime('%H:%M:%S'),
            'consultation_type': slot.consultation_type,
            'fee': str(slot.doctor.consultation_fee),
        }
        appointment.save(update_fields=['patient_card'])
    receipt = payment_receipt(payment)
    return {
        'reply': (
            f'✅ Doctor booking created successfully.\n'
            f'Appointment ID: {appointment.pk}\n'
            f'Dr. {slot.doctor.full_name} ({slot.doctor.specialty})\n'
            f'Day: {slot.day_of_week}\n'
            f'Time: {slot.start_time.strftime("%I:%M %p")}\n'
            f'Payment method: {method}{(" — " + wallet_provider) if wallet_provider else ""}\n'
            f'Payment status: {receipt["payment_status"]}\n'
            f'Amount: ৳{slot.doctor.consultation_fee}'
        ),
        'doctor_recommendation': slot.doctor.specialty,
        'medicines': None,
    }


def _find_test(query):
    test_id = _parse_id(TEST_RE, query)
    if test_id:
        return LabTest.objects.filter(pk=test_id, active=True).first()
    lowered = (query or '').lower()
    for t in LabTest.objects.filter(active=True).order_by('name')[:80]:
        if t.name.lower() in lowered or lowered in t.name.lower():
            return t
    return None


def _format_centers_for_test(test):
    offerings = list(LabOffering.objects.filter(test=test, active=True, center__active=True).select_related('center').order_by('center__name'))
    if not offerings:
        return {'reply': f'Sorry, no active diagnostic center was found for {test.name}.', 'doctor_recommendation': None, 'medicines': None}
    lines = [f'Available diagnostic centers for {test.name}:']
    for offer in offerings[:8]:
        lines.append(f'• {offer.center.name} | Fee ৳{offer.fee} | Center ID {offer.center_id}')
        slots = list(offer.weekly_slots.filter(active=True).order_by('day_of_week', 'start_time')[:5])
        for weekly in slots:
            method = 'home/center' if offer.home_collection else 'center only'
            lines.append(
                f'  - Weekly ID {weekly.id} | {weekly.get_day_of_week_display()} {weekly.start_time.strftime("%I:%M %p")} | {method}'
            )
    lines.append('Reply with "add lab slot WEEKLY_ID" to add it to the lab cart.')
    return {'reply': '\n'.join(lines), 'doctor_recommendation': None, 'medicines': None}


def _add_lab_weekly_to_cart(patient, weekly_id):
    weekly = LabWeeklySlot.objects.filter(pk=weekly_id, active=True).first()
    if weekly is None:
        return {'reply': 'Lab weekly schedule was not found. Please choose a valid Weekly ID.', 'doctor_recommendation': None, 'medicines': None}
    with transaction.atomic():
        try:
            slot = resolve_weekly_slot(int(weekly_id), expected_day=weekly.day_of_week, expected_time=weekly.start_time.isoformat())
        except ScheduleConflict as exc:
            return {'reply': str(exc), 'doctor_recommendation': None, 'medicines': None}
        slot = type(slot).objects.select_for_update().select_related('offering__test', 'offering__center').get(pk=slot.pk)
        issue = lab_availability(slot, patient, 'center')
        if issue:
            return {'reply': f'Could not add the selected lab schedule: {issue}', 'doctor_recommendation': None, 'medicines': None}
        item, created = LabCartItem.objects.update_or_create(patient=patient, slot=slot, defaults={'collection_method': 'center', 'address': ''})
        total = lab_amount(slot, 'center')
    return {
        'reply': f'✅ {slot.offering.test.name} at {slot.offering.center.name} was added to the lab cart. Schedule: {weekly.get_day_of_week_display()} {weekly.start_time.strftime("%I:%M %p")} · {slot.starts_at.astimezone(DHAKA):%Y-%m-%d} (Bangladesh time). Total fee: ৳{total}.',
        'doctor_recommendation': None,
        'medicines': None,
    }


def _add_all_medicines(patient, session):
    latest = _latest_model_message(session)
    meds = getattr(latest, 'medicines', None) if latest else None
    if not meds:
        return {'reply': 'I could not find any recent extracted medicine list in this chat. Upload a prescription or ask me to analyze medicines first.', 'doctor_recommendation': None, 'medicines': None}
    added, unavailable, not_found = [], [], []
    with transaction.atomic():
        for med in meds:
            name = _clean(med.get('name', ''))
            if not name:
                continue
            med_row = Medicine.objects.filter(Q(name__icontains=name) | Q(generic_name__icontains=name)).order_by('-in_stock', 'id').first()
            if med_row is None:
                not_found.append(name)
                continue
            if not med_row.in_stock:
                unavailable.append(med_row.name)
                continue
            row = MedicineCartItem.objects.filter(patient=patient, medicine=med_row).first()
            if row is None:
                MedicineCartItem.objects.create(patient=patient, medicine=med_row, quantity=1)
            elif row.quantity < 10:
                row.quantity += 1
                row.save(update_fields=['quantity'])
            added.append(med_row.name)
    parts = []
    if added:
        parts.append('Added to medicine cart: ' + ', '.join(added) + '.')
    if unavailable:
        parts.append('Out of stock: ' + ', '.join(unavailable) + '.')
    if not_found:
        parts.append('Not found in current medicine database: ' + ', '.join(not_found) + '.')
    if not parts:
        parts.append('No medicine could be added to the cart.')
    return {'reply': '\n'.join(parts), 'doctor_recommendation': None, 'medicines': meds}


def handle_action_request(patient, session, query):
    try:
        text = _clean(query).lower()
        if not text:
            return None

        if 'add all' in text and ('medicine' in text or 'cart' in text):
            return _add_all_medicines(patient, session)

        if text.startswith('book doctor') or (text.startswith('dr ') and 'slot' not in text) or 'book dr' in text:
            doctor = _find_doctor(query)
            if doctor:
                _, reply = _format_slots(doctor)
                return {'reply': reply, 'doctor_recommendation': doctor.specialty, 'medicines': None}

        if text.startswith('choose slot') or text.startswith('select slot'):
            slot_id = _parse_id(SLOT_RE, query)
            if slot_id:
                slot = DoctorSlot.objects.filter(pk=slot_id).select_related('doctor').first()
                if slot:
                    return _payment_prompt_for_slot(slot)

        if 'for slot' in text and any(key in text for key in ('pay later', 'bkash', 'nagad', 'rocket', 'card')):
            slot_id = _parse_id(SLOT_RE, query)
            if slot_id:
                slot = DoctorSlot.objects.filter(pk=slot_id).select_related('doctor').first()
                if slot:
                    if 'pay later' in text:
                        return _create_appointment(patient, slot, Payment.Method.PAY_LATER)
                    if 'bkash' in text:
                        return _create_appointment(patient, slot, Payment.Method.WALLET, 'bkash')
                    if 'nagad' in text:
                        return _create_appointment(patient, slot, Payment.Method.WALLET, 'nagad')
                    if 'rocket' in text:
                        return _create_appointment(patient, slot, Payment.Method.WALLET, 'rocket')
                    if 'card' in text:
                        return _create_appointment(patient, slot, Payment.Method.CARD)

        if text.startswith('show centers for') or text.startswith('show diagnostic') or text.startswith('show labs for'):
            test = _find_test(query)
            if test:
                return _format_centers_for_test(test)

        if text.startswith('add lab slot') or text.startswith('choose weekly'):
            weekly_id = _parse_id(WEEKLY_RE, query)
            if weekly_id:
                return _add_lab_weekly_to_cart(patient, weekly_id)
    except Exception as exc:
        return {'reply': f'Action could not be completed right now: {exc}', 'doctor_recommendation': None, 'medicines': None}

    return None
