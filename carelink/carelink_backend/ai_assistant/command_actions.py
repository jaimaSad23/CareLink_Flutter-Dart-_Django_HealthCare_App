"""Conversation-scoped actions. Only live catalogue choices and authenticated users.

The model may resolve a displayed option, but never invent an ID, price, patient,
collection address or permission to write. Mutations reuse the regular APIs.
"""
import re
from types import SimpleNamespace
from uuid import uuid4
from rest_framework.exceptions import APIException
from labs.models import LabTest
from medicines.models import Medicine
from medicines.cart_views import MedicineCartView
from django.db import transaction
from labs.views import SlotsView, offerings
from labs.cart_views import LabCartView
from doctors.api.booking_views import AppointmentConfirmView
from . import understanding as nl
from .entity_lookup import tests_in, test_payload

ADD = re.compile(r'\b(?:add|cart|include)\b|যোগ কর|কার্টে|অ্যাড|\b(?:add koro|add kore dao)\b', re.I)
CONFIRM = re.compile(r'^(?:(?:please|yes|okay|ok)\s+)*(?:confirm(?: and add)?|add(?: it| to (?:the )?(?:lab )?cart)?|do it|go ahead|proceed|continue|নিশ্চিত করো|যোগ করো)(?:\s+please)?$', re.I)
NEGATIVE = re.compile(r"\b(?:don't|dont|do not|not|never|cancel|stop|no)\b|করো না|করবেন না|বাতিল", re.I)


def reply(text, actions=None):
    return {'reply': text, 'doctor_recommendation': None, 'medicines': None, 'actions': actions or {}}


def choice(label, command, **extra):
    return {'label': label, 'command': command, **extra}


def clock(value):
    h, m = map(int, value[:5].split(':'))
    return f'{h % 12 or 12}:{m:02d} {"PM" if h >= 12 else "AM"}'


def stage(name, text, options, **state):
    if name == 'slot':
        return reply(text + '\nChoose a weekday, then a time, or say both (e.g. Monday at 4 PM). The next date is calculated when you confirm.',
                     {'lab_stage': name, 'lab_options': options, **state})
    lines = '\n'.join(f'{i}. {o["label"]}' for i, o in enumerate(options[:8], 1))
    if len(options) > 8:
        lines += '\nMore times are listed below. You can say any available weekday and time.'
    return reply(text + ('\n\n' + lines + '\n\nSay or type your choice, or tap it.' if lines else ''),
                 {'lab_stage': name, 'lab_options': options, **state})


def centers(test):
    rows = list(offerings().filter(test=test).order_by('fee', 'center__name'))
    opts = [choice(f'{o.center.name} — ৳{o.fee}', f'lab center id {o.pk}', id=o.pk, name=o.center.name) for o in rows]
    if not opts:
        return reply(f'{test.name} has no available diagnostic center.')
    return stage('center', f'Which diagnostic center for {test.name}?', opts, lab_test_id=test.pk)


def slots(patient, offering):
    rows = SlotsView().get(SimpleNamespace(user=patient, query_params={'weekly_only': '1'}), offering.pk).data
    rows = sorted(rows, key=lambda r: (r['day_of_week'], r['start_time']))
    opts = [choice(f"{nl.WEEKDAYS[r['day_of_week']-1].title()} · {clock(r['start_time'])}",
                   f"lab slot id {r['weekly_slot_id']}", id=r['weekly_slot_id'],
                   day_of_week=nl.WEEKDAYS[r['day_of_week']-1], start_time=r['start_time']) for r in rows]
    if not opts:
        return centers(offering.test)
    return stage('slot', f'Choose an available time at {offering.center.name}.', opts,
                 lab_test_id=offering.test_id, lab_offering_id=offering.pk)


def weekly_label(selected):
    return f"{selected['day_of_week'].title()} · {clock(selected['start_time'])}"


def method(offering, selected):
    selected = {**selected, 'label': weekly_label(selected)}
    selected.pop('starts_at', None)
    opts = [choice(f'Visit center — ৳{offering.fee}', 'lab collection center', name='center')]
    if offering.home_collection:
        opts.append(choice(f'Home collection — ৳{offering.fee + offering.home_fee}', 'lab collection home', name='home'))
    return stage('method', 'How should the sample be collected?', opts,
                 lab_test_id=offering.test_id, lab_offering_id=offering.pk, lab_selected=selected)


def review(offering, selected, collection, address=''):
    fee = offering.fee + (offering.home_fee if collection == 'home' else 0)
    return stage('confirm', f"{offering.test.name} at {offering.center.name}\n{weekly_label(selected)}\n"
                 f"{'Home collection' if collection == 'home' else 'Visit diagnostic center'} · ৳{fee}.\n"
                 'Say “confirm” or “add” to add this selection to your lab cart. No payment is made.',
                 [choice('Confirm & add to lab cart', 'confirm')], lab_test_id=offering.test_id,
                 lab_offering_id=offering.pk, lab_selected=selected, lab_method=collection,
                 lab_address=address, lab_fee=str(fee))


def pick(query, opts, kind):
    text = nl.clean(query)
    exact = next((o for o in opts if text == nl.clean(o['command'])), None)
    if exact:
        return exact
    if kind == 'slot':
        idx = nl.slot_by_time(query, opts)
        if idx is not None:
            return opts[idx]
        # Do not reinterpret a time or weekday as an ordinal.
        if any(day in text for day in nl.WEEKDAYS) or re.search(r'\d\s*(?:am|pm|:)', text):
            return None
    n = nl.ordinal(query, len(opts))
    if n:
        return opts[n - 1]
    names = [o.get('name', o['label']) for o in opts]
    idx = nl.by_name(query, names) if kind != 'slot' else None
    if idx is not None:
        return opts[idx]
    if len(opts) == 1 and (nl.is_yes(query) or CONFIRM.fullmatch(text)):
        return opts[0]
    return None


def lab_reply(patient, query, previous):
    actions = previous.actions or {} if previous else {}
    text = nl.clean(query)
    name = actions.get('lab_stage')
    if name and (NEGATIVE.search(text) or nl.is_no(text)) and name != 'address':
        return reply('Lab selection cancelled. Nothing has been added.')
    if name == 'address' and text in ('cancel', 'cancel lab selection', 'বাতিল', 'no', 'not now', 'না'):
        return reply('Lab selection cancelled. Nothing has been added.')
    # Start a flow from a displayed test, a prescription's exact test, or a named test.
    if not name:
        if NEGATIVE.search(text) or not ADD.search(text) or re.search(r'\b(?:what|why|how|where|whether)\b', text):
            return None
        displayed = actions.get('lab_tests') or []
        if not displayed and actions.get('tests'):
            displayed = [test_payload(t) for t in LabTest.objects.filter(active=True, pk__in=[x['test_id'] for x in actions['tests'] if x.get('test_id')])]
        matched = tests_in(query)
        if not displayed and not matched:
            return None
        opts = [choice(t['name'], f"add test id {t['id']}", id=t['id'], name=t['name']) for t in displayed if t.get('min_fee') is not None]
        chosen = pick(query, opts, 'test') if opts else None
        if not chosen and matched:
            ids = {t.pk for t in matched}
            if opts:
                matches = [o for o in opts if o['id'] in ids]
                chosen = matches[0] if len(matches) == 1 else None
            elif len(matched) == 1:
                chosen = {'id': matched[0].pk}
        if not chosen and len(opts) == 1 and re.fullmatch(r'(?:please )?(?:add|add it|add to (?:the )?(?:lab )?cart|add please|যোগ করো|অ্যাড করো|add koro|add kore dao)', text):
            chosen = opts[0]
        if chosen:
            test = LabTest.objects.filter(pk=chosen['id'], active=True).first()
            return centers(test) if test else reply('That test is no longer available.')
        if opts:
            return stage('test', 'Which test should I add?', opts)
        return None
    if name != 'address' and re.search(r'\b(?:doctor|dr|appointment)\b', text):
        return None
    if name != 'address' and tests_in(query) and re.search(r'\b(?:test|check|price|details)\b', text) and not ADD.search(text):
        return None
    if name == 'test':
        selected = pick(query, actions.get('lab_options', []), 'test')
        if selected:
            test = LabTest.objects.filter(pk=selected['id'], active=True).first()
            return centers(test) if test else reply('That test is no longer available.')
    elif name == 'center':
        selected = pick(query, actions.get('lab_options', []), 'center')
        if selected:
            offering = offerings().filter(pk=selected['id'], test_id=actions.get('lab_test_id')).first()
            return slots(patient, offering) if offering else reply('That center is no longer available. Search for the test again.')
    else:
        offering = offerings().filter(pk=actions.get('lab_offering_id'), test_id=actions.get('lab_test_id')).first()
        if not offering:
            return reply('That test offering is no longer available. Search for the test again.')
        selected = actions.get('lab_selected')
        if name == 'slot':
            options = actions.get('lab_options', [])
            day_text = text
            for bn, en in nl.BANGLA_DAYS.items():
                day_text = day_text.replace(bn, en)
            day = next((d for d in nl.WEEKDAYS if re.fullmatch(r'(?:on |choose |select )?' + d + r'(?: please)?', day_text)), None)
            if day:
                times = [o for o in options if o['day_of_week'] == day]
                if times:
                    return reply(f"{day.title()}: " + ', '.join(clock(o['start_time']) for o in times) + '. Say the time or tap it.',
                                 {**actions, 'lab_selected_day': nl.WEEKDAYS.index(day) + 1})
                return reply(f'No available times on {day.title()}. Choose another weekday.', actions)
            selected_day = actions.get('lab_selected_day')
            explicit_day = any(d in day_text for d in nl.WEEKDAYS)
            candidates = options if not selected_day or explicit_day or text.startswith('lab slot id ') else [o for o in options if o['day_of_week'] == nl.WEEKDAYS[selected_day - 1]]
            chosen = pick(query, candidates, 'slot')
            if chosen:
                return method(offering, chosen)
        elif name == 'method':
            chosen = pick(query, actions.get('lab_options', []), 'method')
            if not chosen:
                if re.search(r'\bhome\b|বাসায়|বাসায়|বাড়ি', text) and offering.home_collection:
                    chosen = {'name': 'home'}
                elif re.search(r'\b(?:center|centre|clinic|physical|visit)\b|সেন্টার', text):
                    chosen = {'name': 'center'}
            if chosen:
                if chosen['name'] == 'home':
                    return stage('address', 'Please type or say the full home collection address.', [],
                                 lab_test_id=offering.test_id, lab_offering_id=offering.pk, lab_selected=selected)
                return review(offering, selected, 'center')
        elif name == 'address':
            if 5 <= len(query.strip()) <= 300 and not nl.is_yes(query) and not CONFIRM.fullmatch(text):
                return review(offering, selected, 'home', query.strip())
        elif name == 'confirm':
            if CONFIRM.fullmatch(text) or text in {'yes', 'yes please', 'okay', 'ok', 'sure', 'হ্যাঁ', 'জি', 'ঠিক আছে'}:
                collection = actions['lab_method']
                fee = offering.fee + (offering.home_fee if collection == 'home' else 0)
                if str(fee) != actions.get('lab_fee'):
                    return review(offering, selected, collection, actions.get('lab_address', ''))
                try:
                    response = LabCartView().post(SimpleNamespace(user=patient, data={
                        'weekly_slot_id': selected['id'],
                        'expected_day_of_week': nl.WEEKDAYS.index(selected['day_of_week'].lower()) + 1,
                        'expected_start_time': selected['start_time'],
                        'collection_method': collection, 'address': actions.get('lab_address', '')}))
                except APIException as exc:
                    return reply(f'Could not add the test: {exc.detail}', actions)
                if response.status_code >= 400:
                    return reply(f"Could not add the test: {response.data.get('detail', 'Schedule unavailable')}. Choose a new time.",
                                 slots(patient, offering)['actions'])
                added = next((row for row in response.data if row.get('just_added')), None)
                schedule = weekly_label(selected)
                if added:
                    schedule += f" · {added['starts_at'][:10]} (BD time)"
                return reply(f"Added {offering.test.name} at {offering.center.name} to your lab cart. {schedule}. Fee ৳{fee}. No payment has been made.",
                             {'cart_changed': 'lab', 'receipt': {'type': 'lab', 'title': 'Added to lab cart', 'status': 'in_cart', 'headline': offering.test.name,
                                 'subline': offering.center.name, 'rows': [{'icon': 'event', 'label': 'Schedule', 'value': schedule},
                                 {'icon': 'home' if collection == 'home' else 'clinic', 'label': 'Collection', 'value': 'Home collection' if collection == 'home' else 'Visit center'}],
                                 'total_label': 'Fee', 'total': f'৳{fee}', 'action': 'lab_cart'}})
    return reply('Please choose one of the displayed options, or say “cancel lab selection”.', actions)


PAYMENT_CHOICES = {
    'pay_later': ('pay_later', '', 'Pay at consultation'),
    'bkash': ('wallet', 'bkash', 'bKash'),
    'nagad': ('wallet', 'nagad', 'Nagad'),
    'rocket': ('wallet', 'rocket', 'Rocket'),
    'card': ('card', '', 'Card'),
}


def doctor_checkout(doctor, slot):
    mode = 'Video consultation' if slot['consultation_type'] == 'video' else 'Physical visit'
    actions = {'doctor_payment_stage': 'method', 'checkout_id': str(uuid4()),
               'selected_doctor': doctor.pk, 'selected_slot': slot['id'],
               'specialty': doctor.specialty, 'fee': str(doctor.consultation_fee),
               'doctor_name': doctor.full_name, 'day': slot['day_of_week'],
               'time': clock(slot['start_time']), 'mode': mode}
    return reply(f"Appointment selection confirmed: {doctor.full_name}, {actions['day']} at {actions['time']} ({mode}). "
                 f"Consultation fee ৳{actions['fee']}. Choose your payment method. CareLink records your checkout selection without transferring money. No appointment has been created yet.", actions)


def payment_choice(query):
    text = nl.clean(query)
    if NEGATIVE.search(text):
        return None
    match = re.fullmatch(r'(?:please )?(?:(?:i want to pay|pay|payment|choose|select|use|with) (?:with |by |via |using )?)?(?:the )?(pay later|pay at consultation|cash|cash at clinic|bkash|b kash|nagad|rocket|card|credit card|debit card|বিকাশ|নগদ|রকেট|কার্ড|পরে দেব)(?: please| diye| diye pay korbo)?', text)
    if not match:
        return None
    return {'pay later':'pay_later', 'pay at consultation':'pay_later', 'cash':'pay_later',
            'cash at clinic':'pay_later','b kash':'bkash','credit card':'card','debit card':'card',
            'বিকাশ':'bkash','নগদ':'nagad','রকেট':'rocket','কার্ড':'card','পরে দেব':'pay_later'}.get(match[1], match[1])


def payment_reply(patient, query, previous):
    actions = dict(previous.actions or {}) if previous else {}
    actions.pop('test_payment_available', None)  # legacy chat state only
    popup = re.fullmatch(r'checkout payment ([0-9a-f-]{36}) (pay_later|bkash|nagad|rocket|card)', query.strip(), re.I)
    if query.strip().lower().startswith('checkout payment'):
        if not popup:
            return reply('Invalid checkout selection.', {**actions, 'checkout_error': True})
        reference, method_key = popup[1].lower(), popup[2].lower()
        if not actions.get('doctor_payment_stage'):
            if (actions.get('completed_checkout_id') == reference and actions.get('completed_payment_choice') == method_key
                    and (actions.get('receipt') or {}).get('type') == 'appointment'):
                actions.pop('checkout_error', None)
                return reply('This appointment has already been submitted.', actions)
            return reply('This checkout is no longer active. Review your latest selection.', {**actions, 'checkout_error': True})
        if actions.get('checkout_id') != reference:
            return reply('This checkout is no longer active. Review your latest selection.', {**actions, 'checkout_error': True})
        actions.update(doctor_payment_stage='confirm', payment_choice=method_key)
        query = 'confirm payment'
    actions.pop('checkout_error', None)
    text = nl.clean(query)
    confirm = bool(re.fullmatch(r'(?:please )?(?:confirm(?: payment| booking| appointment)?|book(?: it| appointment)?|pay now|proceed|continue|yes(?: please)?|okay|ok|go ahead|do it|হ্যাঁ|জি|ঠিক আছে|নিশ্চিত করো|confirm koro)(?: please)?', text))
    if not actions.get('doctor_payment_stage'):
        if confirm and (actions.get('receipt') or {}).get('type') == 'appointment':
            return reply('This appointment has already been submitted. No new booking or payment was created.', actions)
        return None
    if NEGATIVE.search(text) or nl.is_no(text):
        return reply('Checkout cancelled. No appointment or payment was created.')
    if nl.wants_change(query) or text in ('change schedule', 'change time', 'show slots'):
        from .conversation_actions import doctor_schedule
        from doctors.models import Doctor
        doctor = Doctor.objects.filter(pk=actions['selected_doctor'], is_active=True).first()
        return doctor_schedule(doctor) if doctor else reply('This doctor is no longer available.')
    if text in ('change payment', 'change payment method', 'payment options'):
        actions.pop('payment_choice', None)
        actions['doctor_payment_stage'] = 'method'
        return reply('Choose a different payment method.', actions)
    selected = payment_choice(query)
    if selected:
        actions.update(doctor_payment_stage='confirm', payment_choice=selected)
        label = PAYMENT_CHOICES[selected][2]
        notice = 'Pay at consultation.' if selected == 'pay_later' else 'No money will be transferred by CareLink.'
        return reply(f"{label} selected for ৳{actions['fee']}. {notice} "
                     'Say “confirm payment” to complete checkout and submit your appointment, or change payment.', actions)
    if not confirm or actions['doctor_payment_stage'] != 'confirm':
        return reply('Choose a payment method first: pay later, bKash, Nagad, Rocket, or card.' if actions['doctor_payment_stage'] == 'method'
                     else 'Say “confirm payment” to submit this appointment, “change payment” to choose another method, or “cancel”.', actions)
    choice_key = actions.get('payment_choice')
    if choice_key not in PAYMENT_CHOICES:
        return reply('Choose a valid payment method.', {**actions, 'doctor_payment_stage': 'method'})
    method, provider, label = PAYMENT_CHOICES[choice_key]
    # The caller holds the conversation lock and saves the receipt in the same transaction.
    response = AppointmentConfirmView().post(SimpleNamespace(user=patient, data={
        'slot': actions['selected_slot'], 'patient_note': '', 'checkout_id': actions['checkout_id'],
        'payment_method': method, 'wallet_provider': provider, 'expected_amount': actions['fee']}))
    if response.status_code >= 400:
        return reply(f"Could not complete checkout: {response.data.get('detail', response.data)}. Say ‘change schedule’ to review current availability, or cancel.", {**actions, 'checkout_error': True})
    card = response.data['patient_card']
    status = ('Pay at consultation.' if method == 'pay_later' else
              f'{label} checkout recorded. No money transferred.')
    return reply(f"Appointment request submitted for {card['doctor_name']}, {card['day_of_week']} at {clock(card['time'])}. "
                 f"{status} Awaiting clinic approval.",
                 {'completed_checkout_id': actions['checkout_id'], 'completed_payment_choice': choice_key,
                  'receipt': {'type': 'appointment', 'appointment_data': dict(response.data), 'action': 'appointments'}})


def medicine_reply(patient, query, previous, request):
    """Voice add from the last extracted prescription, never from a guessed drug."""
    if not previous:
        return None
    actions = previous.actions or {}
    meds = previous.medicines or []
    text = nl.clean(query)
    pending = actions.get('medicine_pending')
    if not pending and (not meds or not ADD.search(text) or re.search(r'\b(?:lab|test|cbc|what|why|how|where)\b', text)):
        return None
    if NEGATIVE.search(text) or nl.is_no(text):
        return reply('Medicine selection cancelled. Nothing has been added.') if pending else None
    if pending:
        if re.search(r'\b(?:what|why|how|doctor|appointment|lab test)\b', text):
            return None
        selected = [dict(x) for x in pending]
    else:
        eligible = [m for m in meds if type(m.get('medicine_id')) is int and m.get('in_stock')]
        if not eligible:
            return reply('No exact in-stock medicine from this prescription is available to add.')
        if re.search(r'\b(?:all|everything)\b', text) or (len(eligible) == 1 and re.fullmatch(r'(?:please )?(?:add|add it|add medicine|add medicines|add to (?:the )?(?:medicine )?cart|add please|add koro|যোগ করো)', text)):
            selected = eligible
        else:
            idx = nl.ordinal(query, len(meds))
            named = nl.by_name(query, [m.get('name', '') for m in meds], min_score=0.93)
            chosen = meds[idx-1] if idx else meds[named] if named is not None else None
            if chosen not in eligible:
                return {**reply('Which prescribed medicine? Say its exact name or “add all”.'), 'medicines': meds}
            selected = [chosen]
        selected = [{'id': m['medicine_id'], 'name': m['name'], 'quantity': m.get('cart_quantity')} for m in selected]
    missing = next((m for m in selected if type(m['quantity']) is not int or not 1 <= m['quantity'] <= 10), None)
    if missing:
        if pending:
            match = re.fullmatch(r'(?:quantity )?(\d{1,2})(?: (?:catalogue )?(?:units?|packs?|strips?))?', text)
            if match and 1 <= int(match[1]) <= 10:
                missing['quantity'] = int(match[1])
        missing = next((m for m in selected if type(m['quantity']) is not int or not 1 <= m['quantity'] <= 10), None)
        if missing:
            return reply(f"How many catalogue sale units of {missing['name']} should I add (1–10)? This is a cart quantity, not a dose.", {'medicine_pending': selected})
    if not pending or actions.get('medicine_review') is not True:
        lines = ', '.join(f"{m['name']} × {m['quantity']} sale unit(s)" for m in selected)
        return reply(f'Add {lines} to your medicine cart? Say “confirm” or “add”. A pharmacist must verify the prescription before delivery.',
                     {'medicine_pending': selected, 'medicine_review': True})
    if not (CONFIRM.fullmatch(text) or text in {'yes', 'yes please', 'okay', 'ok', 'sure', 'হ্যাঁ', 'জি', 'ঠিক আছে'}):
        return reply('Say “confirm” to add the reviewed medicines, or “cancel”.', actions)
    try:
        with transaction.atomic():
            for m in selected:
                current = Medicine.objects.filter(pk=m['id'], in_stock=True, price__gte=0).first()
                if not current or re.sub(r'\s+', '', current.name.casefold()) != re.sub(r'\s+', '', m['name'].casefold()):
                    raise ValueError(f"{m['name']} is no longer an exact available catalogue match.")
                MedicineCartView().post(SimpleNamespace(user=patient, data={'medicine_id': m['id'], 'quantity': m['quantity']}, build_absolute_uri=request.build_absolute_uri))
    except (APIException, ValueError) as exc:
        return reply(f'No medicines added: {getattr(exc, "detail", str(exc))}', actions)
    items = [f"{m['name']} × {m['quantity']}" for m in selected]
    return reply('Added to your medicine cart: ' + ', '.join(items) + '. No payment has been made.',
                 {'cart_changed': 'medicine', 'receipt': {'type': 'medicine', 'title': 'Added to medicine cart', 'status': 'in_cart', 'items': items, 'action': 'medicine_cart', 'note': 'Prescription verification is required before delivery.'}})
