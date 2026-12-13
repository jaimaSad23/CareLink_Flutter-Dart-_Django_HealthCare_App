import re
from django.db.models import F
from doctors.models import Doctor
from doctors.api.booking_views import DoctorWeeklySlotsView
from medicines.models import Medicine
from labs.models import LabTest
from .entity_lookup import attach_cards, doctor_detail_reply, lookup_reply, EMERGENCY_RE, words_of
from . import understanding as nl
from .command_actions import NEGATIVE


def normalized(value):
    return re.sub(r'[^a-z0-9]+', '', str(value).casefold())


def medicine_key(value):
    # Keep decimal points, slashes, hyphens and all strength characters.
    return re.sub(r'\s+', '', str(value).casefold())


def plain(reply, actions=None):
    return {'reply': reply, 'doctor_recommendation': None, 'medicines': None, 'actions': actions or {}}


def doctor_list(specialty):
    rows = list(Doctor.objects.filter(is_active=True, specialty__iexact=specialty)
                .order_by(F('rating').desc(nulls_last=True), '-rating_count', 'id')[:5])
    if not rows:
        return plain(f'No active {specialty} doctors are currently listed in CareLink.')
    return plain(f'Here are the available {specialty} doctors. Tap one or type “doctor 1” (or another list number) to see schedules.',
                 {'show_doctors': specialty, 'doctor_ids': [d.pk for d in rows]})


def available_slots(doctor_id):
    # Use the same availability rules as the main doctor directory.
    return [s for s in DoctorWeeklySlotsView().get(None, doctor_id).data
            if s['consultation_type'] in ('physical', 'video')]


def doctor_schedule(doctor):
    slots = available_slots(doctor.pk)
    if not slots:
        return plain(f'{doctor.full_name} has no available consultation slots at the moment. You can ask to see the doctor list again.',
                     {'offer_doctors': doctor.specialty})
    return plain(f'Available schedules for {doctor.full_name}. Choose a time below, or say the weekday, time and consultation mode.',
                 {'show_slots': doctor.pk, 'slot_ids': [s['id'] for s in slots], 'specialty': doctor.specialty})


def direct_reply(query, image, previous):
    if image or EMERGENCY_RE.search(' '.join(words_of(query))):
        return None
    text = re.sub(r'[^\w\s]', '', query.casefold()).strip()
    text = ' '.join(text.split())
    if text in {'hi','hey','hello','good morning','good evening','good afternoon','assalamu alaikum','thanks','thank you'}:
        return plain('Hello! How can I assist you with your health today?')
    if text in {'i feel sick','i feel unwell','i am not feeling well','i dont feel well','feeling not well','not feeling well','feeling sick','i am sick','i feel bad','i am unwell','im not feeling well','im feeling sick','im feeling unwell','i dont feel good','i am feeling unwell'}:
        return plain('I am sorry you are feeling unwell. Can you describe your symptoms, how long they have been present, and how severe they are?')
    actions = (previous.actions or {}) if previous else {}
    specialty = actions.get('offer_doctors') or actions.get('show_doctors') or actions.get('specialty')
    if NEGATIVE.search(nl.clean(query)) and (actions.get('show_slots') or actions.get('selected_slot') or actions.get('doctor_matches') or actions.get('show_doctors')):
        return plain('No appointment was booked. You can choose another schedule or ask for a different doctor.', {k:v for k,v in actions.items() if k not in ('book_now', 'open_booking')})
    # Natural or spoken replies to the options on screen ("the second one",
    # "Saturday 5 pm", "yes show me", "book it") become the exact commands below.
    canonical = canonical_command(query, actions)
    if isinstance(canonical, dict):
        return canonical
    if canonical:
        text = canonical
    list_requests = {'yes','yes please','sure','show doctors','show me the doctors','show list','yes show doctors','show specialists','where','where is the list','i want to see here','show me here','show here','show me the list','show the list','list','show doctor list','see doctors','other doctors','show doctors again','back to doctors'}
    if specialty and text in list_requests:
        return doctor_list(specialty)
    if actions.get('offer_doctors') and text in {'no','no thanks','not now'}:
        return plain('Of course. How else can I help with your health?')
    if actions.get('show_doctors'):
        ids = actions.get('doctor_ids', [])
        # Numbers always refer to the displayed ordering; explicit IDs must also be on that list.
        match = re.fullmatch(r'(?:book |choose |select )?(?:doctor )?(?:(id) )?(\d+)', text)
        chosen = None
        if match:
            n = int(match[2])
            chosen = n if match[1] and n in ids else (ids[n-1] if not match[1] and 1 <= n <= len(ids) else None)
        else:
            name = re.sub(r'^(?:book|choose|select)\s+', '', text)
            variants = {normalized(name), normalized(re.sub(r'^doctor\s+', '', name))}
            matches = [d for d in Doctor.objects.filter(pk__in=ids, is_active=True) if normalized(d.full_name) in variants]
            if len(matches) == 1:
                chosen = matches[0].pk
        if chosen is not None:
            doctor = Doctor.objects.filter(pk=chosen, is_active=True, specialty__iexact=specialty).first()
            if doctor:
                return doctor_schedule(doctor)
            return doctor_list(specialty)
        if match:
            return plain('Please choose a doctor from the displayed list.', actions)
    if actions.get('doctor_matches'):
        # Closest-name list from a typed "dr ..." request: numbers, IDs or names pick a doctor.
        ids = [i for i in actions.get('doctor_matches', []) if isinstance(i, int)]
        match = re.fullmatch(r'(?:book |choose |select |open |show )?(?:dr |doctor )?(?:(id) )?(\d+)', text)
        chosen = None
        if match:
            n = int(match[2])
            chosen = n if match[1] and n in ids else (ids[n-1] if not match[1] and 1 <= n <= len(ids) else None)
        else:
            name = re.sub(r'^(?:book|choose|select|open|show)\s+', '', text)
            variants = {normalized(name), normalized(re.sub(r'^(?:doctor|dr)\s+', '', name))}
            matches = [d for d in Doctor.objects.filter(pk__in=ids, is_active=True) if normalized(d.full_name) in variants
                       or normalized(re.sub(r'^(?:prof\.?\s+)?dr\.?\s+', '', d.full_name, flags=re.I)) in variants]
            if len(matches) == 1:
                chosen = matches[0].pk
        if chosen is not None:
            doctor = Doctor.objects.filter(pk=chosen, is_active=True).first()
            if doctor:
                return doctor_detail_reply(doctor, available_slots, plain)
        if match:
            return plain('Please choose a doctor from the displayed list.', actions)
    if actions.get('show_slots'):
        if text in {'book', 'confirm', 'book appointment', 'confirm appointment', 'yes', 'okay', 'do it'}:
            return plain('Which available day, time and consultation mode should I book? You can say the day and time.', actions)
        match = re.fullmatch(r'(?:choose |select |book )?(?:slot |schedule )?(?:(id) )?(\d+)', text)
        if match:
            ids = actions.get('slot_ids', [])
            n = int(match[2])
            chosen = n if match[1] and n in ids else (ids[n-1] if not match[1] and 1 <= n <= len(ids) else None)
            doctor = Doctor.objects.filter(pk=actions['show_slots'], is_active=True).first()
            slot = next((s for s in available_slots(doctor.pk) if s['id'] == chosen), None) if doctor else None
            if slot:
                if text.startswith('book '):
                    return book_now_reply(doctor, slot)
                return plain(f"You selected {doctor.full_name}, {slot['day_of_week']} at {nl_time(slot['start_time'])} ({slot['consultation_type']}). Fee: ৳{doctor.consultation_fee}. Say “confirm” or “book appointment” to submit this request with pay later, or say “review payment” to choose a different payment method.",
                             {'selected_doctor': doctor.pk, 'selected_slot': chosen, 'specialty': doctor.specialty})
            return doctor_schedule(doctor) if doctor else plain('This doctor is no longer available.')
    if actions.get('selected_doctor') and actions.get('selected_slot'):
        doctor = Doctor.objects.filter(pk=actions['selected_doctor'], is_active=True).first()
        if text in {'book appointment','book consultation','confirm appointment','proceed to payment','book','confirm'}:
            slot = next((s for s in available_slots(doctor.pk) if s['id'] == actions['selected_slot']), None) if doctor else None
            if slot and text == 'proceed to payment':
                return plain('Review the appointment and payment details before confirming.', {**actions, 'open_booking': True})
            if slot:
                return book_now_reply(doctor, slot)  # "book" / "confirm" books straight away
            return doctor_schedule(doctor) if doctor else plain('This doctor is no longer available.')
        if text in {'change schedule','change slot','show schedules','show slots'}:
            return doctor_schedule(doctor) if doctor else plain('This doctor is no longer available.')
    # "Book Dr Anita on Saturday at 5 pm" works from anywhere in the chat.
    one_shot = one_shot_booking(query)
    if one_shot:
        return one_shot
    # Typed doctor names, lab tests and medicines are answered from the CareLink database.
    return lookup_reply(query, plain, available_slots, doctor_list)


def explicit_cart_quantity(written, form):
    # A cart item is a catalogue sales unit, not necessarily one tablet.
    match = re.fullmatch(r'\s*(\d+)\s*(strips?|packs?|bottles?|tablets?|capsules?)\s*', written.casefold())
    if not match:
        return None
    count, unit = int(match[1]), match[2].rstrip('s')
    f = form.casefold()
    pack = re.search(r'(strip|pack)\s+of\s+(\d+)', f)
    if unit in ('strip', 'pack', 'bottle') and re.search(r'\b'+unit+r'\b', f):
        qty = count
    elif unit in ('tablet','capsule') and unit in f and pack and int(pack[2]) > 0:
        qty = (count + int(pack[2]) - 1) // int(pack[2])
    else:
        return None
    return qty if 1 <= qty <= 10 else None


def quantity_from_written_instructions(med, form):
    qty = explicit_cart_quantity(med.get('written_quantity',''), form)
    if qty is not None:
        return qty
    if med.get('written_quantity','').casefold().strip() not in ('','not specified','not clear','unknown'):
        return None
    dose = re.fullmatch(r'(\d+)\s*(tablets?|capsules?)', med.get('dosage','').strip().casefold())
    duration = re.fullmatch(r'(\d+)\s*days?', med.get('duration','').strip().casefold())
    frequency = med.get('frequency','').strip().casefold()
    times = {'once daily':1, 'twice daily':2, 'three times daily':3, 'four times daily':4,
             '1 time daily':1,'2 times daily':2,'3 times daily':3,'4 times daily':4,
             'once a day':1,'twice a day':2,'three times a day':3,'four times a day':4}.get(frequency)
    if not dose or not duration or not times:
        return None
    return explicit_cart_quantity(f'{int(dose[1])*int(duration[1])*times} {dose[2]}', form)


def prepare_actions(result, image, query=''):
    actions = {}
    if result.get('intent') == 'emergency':
        actions['emergency_call'] = True
        # critical: the app calls 999 straight away; urgent: it shows 999 and family numbers.
        actions['emergency_level'] = 'critical' if result.get('emergency_level') == 'critical' else 'urgent'
    specialty = result.get('doctor_recommendation')
    if specialty and result.get('intent') in {'symptoms','general','report','prescription'}:
        names = list(Doctor.objects.filter(is_active=True).values_list('specialty',flat=True).distinct())
        exact = next((s for s in names if normalized(s)==normalized(specialty)), None)
        if exact:
            actions['offer_doctors'] = exact
            result['doctor_recommendation'] = exact
        else:
            result['doctor_recommendation'] = None
            result['reply'] += '\n\nThis specialty is not currently listed in CareLink. Please seek an appropriate clinician.'
    else:
        result['doctor_recommendation'] = None
    if image and result.get('intent') == 'prescription':
        # Full catalogue names only: never choose a different strength or brand.
        catalogue = list(Medicine.objects.all().values('id','name','in_stock','dosage_form','price'))
        used = set()
        for med in result.get('medicines') or []:
            matches = [m for m in catalogue if medicine_key(m['name']) == medicine_key(med['name'])]
            if len(matches)==1 and matches[0]['id'] not in used:
                m=matches[0]
                used.add(m['id'])
                med.update(medicine_id=m['id'], catalogue_name=m['name'], in_stock=bool(m['in_stock'] and m['price']>=0), dosage_form=m['dosage_form'], cart_quantity=quantity_from_written_instructions(med,m['dosage_form']))
            else:
                med.update(medicine_id=None, in_stock=False)
        tests = list(LabTest.objects.filter(active=True).values('id','name','code'))
        selected = []
        seen = set()
        for name in result.get('tests') or []:
            matches = [t for t in tests if normalized(name) in (normalized(t['name']),normalized(t['code']))]
            key = matches[0]['id'] if len(matches)==1 else normalized(name)
            if key in seen: continue
            seen.add(key)
            selected.append({'name': name, 'test_id': matches[0]['id'] if len(matches)==1 else None})
        actions['tests'] = selected
        if result.get('medicines'):
            lines = ['These are the possible purposes of the medicines shown on your prescription:']
            for med in result['medicines']:
                purpose = med.get('purpose', '').strip()
                lines.append(f"• {med['name']}: {purpose or 'Purpose not clear from the prescription.'}")
            lines.append('Only your prescribing clinician can confirm why each was prescribed. Verify the extracted instructions with your pharmacist.')
            result['reply'] = '\n\n'.join(lines)

    else:
        result['medicines'] = None
    result['actions'] = actions
    if not image and query and result.get('intent') not in {'emergency', 'greeting', 'unrelated', 'vague'}:
        # e.g. "what does a high value in my CBC mean?" keeps the AI explanation and adds the CBC card.
        attach_cards(result, query)
    for key in ('tests', 'intent', 'emergency_level', 'choice', 'model_used'):
        result.pop(key, None)
    return result


def _slot_rows(actions):
    ids = [i for i in actions.get('slot_ids') or [] if isinstance(i, int)]
    try:
        live = {s['id']: s for s in available_slots(actions['show_slots'])}
    except Exception:
        live = {}
    return [live[i] for i in ids if i in live], ids


def canonical_command(query, actions):
    """Map a natural reply to "doctor N" / "slot N" / "show doctors" / "book appointment".

    Returns a command string, a finished reply dict (for specialty choices) or None.
    """
    if not actions or NEGATIVE.search(nl.clean(query)) or re.search(r'\bid\b', nl.clean(query)):
        return None  # "doctor id 7" refers to a database ID, handled below
    doctor_ids = actions.get('doctor_ids') if actions.get('show_doctors') else actions.get('doctor_matches')
    doctor_ids = [i for i in doctor_ids or [] if isinstance(i, int)]
    if doctor_ids:
        n = nl.ordinal(query, len(doctor_ids))
        if n is None:
            names = dict(Doctor.objects.filter(pk__in=doctor_ids).values_list('pk', 'full_name'))
            idx = nl.by_name(query, [names.get(i, '') for i in doctor_ids])
            n = idx + 1 if idx is not None else None
        if n is not None:
            if wants_to_book(query):
                doctor = Doctor.objects.filter(pk=doctor_ids[n - 1], is_active=True).first()
                booked = doctor and book_by_time(doctor, query)
                if booked:
                    return booked
            return f'doctor {n}'
    if actions.get('show_slots'):
        rows, ids = _slot_rows(actions)
        n = nl.ordinal(query, len(ids))
        if any(day in nl.clean(query) for day in nl.WEEKDAYS) or re.search(r'\d\s*(?:am|pm|:)', nl.clean(query)):
            n = None
        if n is None and rows:
            idx = nl.slot_by_time(query, rows)
            n = ids.index(rows[idx]['id']) + 1 if idx is not None else None
        if n is None and len(rows) == 1 and (nl.clean(query) in ('yes','yes please','okay','ok','sure','হ্যাঁ','জি','ঠিক আছে') or re.fullmatch(r'(?:book|confirm|book appointment|confirm appointment|do it)', nl.clean(query))):
            n = ids.index(rows[0]['id']) + 1
        if n is not None:
            if wants_to_book(query) or nl.is_yes(query):
                # "Book the Saturday 5 pm one": choose and book in one step.
                doctor = Doctor.objects.filter(pk=actions['show_slots'], is_active=True).first()
                slot = next((r for r in rows if r['id'] == ids[n - 1]), None)
                if doctor and slot:
                    return book_now_reply(doctor, slot)
            return f'slot {n}'
    if actions.get('selected_doctor') and actions.get('selected_slot'):
        if nl.wants_change(query):
            return 'change schedule'
        if re.search(r'\b(?:payment|pay now|proceed|review)\b', nl.clean(query)):
            return 'proceed to payment'
        if (nl.wants_booking(query) or re.fullmatch(r'(?:do it|go ahead)', nl.clean(query))) and not re.search(r'\b(?:how|why|what|whether|but|if|maybe)\b', nl.clean(query)):
            return 'book appointment'
    if actions.get('specialties'):
        names = [str(x) for x in actions['specialties']]
        n = nl.ordinal(query, len(names))
        idx = n - 1 if n else nl.by_name(query, names)
        if idx is not None:
            return doctor_list(names[idx])
    specialty = actions.get('offer_doctors') or actions.get('show_doctors')
    if specialty:
        if nl.is_no(query) and actions.get('offer_doctors'):
            return 'no'
        if nl.wants_list(query):
            return 'show doctors'
    return None


def options_on_screen(actions):
    """Numbered options the patient is looking at, for the AI to resolve free-form choices."""
    actions = actions or {}
    lines, kind = [], None
    doctor_ids = actions.get('doctor_ids') if actions.get('show_doctors') else actions.get('doctor_matches')
    if doctor_ids:
        names = {d.pk: d for d in Doctor.objects.filter(pk__in=doctor_ids)}
        kind = 'doctor'
        for i, pk in enumerate(doctor_ids, 1):
            d = names.get(pk)
            if d:
                lines.append(f'{i}. {d.full_name} ({d.specialty}, {d.hospital}, fee {d.consultation_fee})')
    elif actions.get('show_slots'):
        rows, ids = _slot_rows(actions)
        kind = 'slot'
        for i, sid in enumerate(ids, 1):
            row = next((r for r in rows if r['id'] == sid), None)
            if row:
                lines.append(f"{i}. every {row['day_of_week']} at {row['start_time'][:5]} ({row['consultation_type']})")
    elif actions.get('specialties'):
        kind = 'specialty'
        lines = [f'{i}. {name}' for i, name in enumerate(actions['specialties'], 1)]
    if not lines:
        return None, []
    return kind, lines


def command_for_choice(kind, number):
    return {'doctor': f'doctor {number}', 'slot': f'slot {number}', 'specialty': f'specialty {number}'}.get(kind)


BOOK_VERB = re.compile(r'\b(?:book|confirm|reserve|schedule|fix|বুক|নিশ্চিত)\b')


def wants_to_book(query):
    return bool(BOOK_VERB.search(nl.clean(query))) and not NEGATIVE.search(nl.clean(query)) and not re.search(r'\b(?:how|why|what|whether)\b', nl.clean(query))


def book_now_reply(doctor, slot):
    """Tells the app to book this slot immediately (the patient said book / confirm)."""
    time_text = nl_time(slot['start_time'])
    mode = 'video consultation' if slot['consultation_type'] == 'video' else 'in-clinic visit'
    return plain(f"Booking {doctor.full_name} for {slot['day_of_week']} at {time_text} ({mode}). "
                 f"Fee ৳{doctor.consultation_fee}, pay later at the clinic.",
                 {'selected_doctor': doctor.pk, 'selected_slot': slot['id'], 'specialty': doctor.specialty,
                  'open_booking': True, 'book_now': True, 'fee': str(doctor.consultation_fee)})


def nl_time(value):
    hour, minute = (int(x) for x in str(value)[:5].split(':'))
    return f"{hour % 12 or 12}:{minute:02d} {'PM' if hour >= 12 else 'AM'}"


def book_by_time(doctor, query):
    """Book a doctor's slot named by weekday/time in the same sentence, else None."""
    rows = available_slots(doctor.pk)
    # "doctor 2", "number 2", "option 2" name the doctor, not the time.
    when = re.sub(r'\b(?:doctor|dr|number|no|option|choice)\s+\w+', ' ', nl.clean(query))
    idx = nl.slot_by_time(when, rows) if rows else None
    return book_now_reply(doctor, rows[idx]) if idx is not None else None


def one_shot_booking(query):
    """"Book Dr Borhan Saturday 9 am" without going through the lists first."""
    if not wants_to_book(query):
        return None
    doctors = list(Doctor.objects.filter(is_active=True).only('id', 'full_name'))
    # Only a clearly spelled name books directly; near-misses get the "did you mean" list.
    idx = nl.by_name(query, [d.full_name for d in doctors], min_score=0.93) if doctors else None
    if idx is None:
        return None
    doctor = Doctor.objects.get(pk=doctors[idx].pk)
    return book_by_time(doctor, query) or doctor_detail_reply(doctor, available_slots, plain)
