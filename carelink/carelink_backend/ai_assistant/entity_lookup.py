"""Typed lookups for the CareLink assistant: doctors, lab tests and medicines.

These run before Gemini so that "dr Jaima", "book appointment with doctor Rahman",
"cbc" or "tell me about napa" are answered from the CareLink database, with the
same action metadata the Flutter chat already understands (show_slots, show_doctors,
offer_doctors) plus three new ones:

* doctor_profile: <doctor id>          -> doctor details card with "Book appointment"
* doctor_matches: [doctor ids]         -> closest doctors when a name was not found
* lab_tests: [test detail dicts]       -> lab test details with "Add to lab cart"
* medicine_info: [medicine dicts]      -> details only; ordering needs a prescription
* specialties: [names]                 -> specialty chips when no doctor was named
"""
import difflib
import re
from decimal import Decimal

from django.db.models import Count, Max, Min, Q
from django.db.models.functions import Lower

from doctors.models import Doctor
from labs.models import LabTest
from medicines.models import Medicine

PRESCRIPTION_NOTICE = ('You can’t order medicine from the assistant without a valid prescription. '
                       'Upload your prescription so a pharmacist can verify it, or ask your doctor.')

# Red flags are always left to the main AI, which gives emergency guidance.
EMERGENCY_RE = re.compile(
    r'\b(chest pain|can\'?t breathe|cannot breathe|difficulty breathing|short(ness)? of breath|unconscious|'
    r'fainted|seizure|stroke|heart attack|severe bleeding|bleeding heavily|suicid\w*|kill myself|overdose|'
    r'poison\w*|emergency|choking|paralys\w*|severe pain|collapsed|not waking up|not breathing|stopped breathing|passed out)\b')
SYMPTOM_RE = re.compile(
    r'\b(i have|i\'?ve|i am having|im having|i feel|i\'?m feeling|feeling|suffering|pain|ache|aching|hurts?|'
    r'since|for \d+ days?|burning|fever|vomit\w*|cough\w*|dizzy|swelling|rash)\b')
INTERPRET_RE = re.compile(
    r'\b(mean|means|meaning|normal range|results?|high|low|elevated|interpret\w*|explain my|my report|'
    r'reading|level|levels|value|values|positive|negative)\b|\d+\s*(mg/dl|mmol|g/dl|%|iu|miu)')
TEST_INTENT_RE = re.compile(
    r'\b(test|tests|lab|labs|checkup|check up|check-up|investigation|screening|book|add|cart|price|prices|cost|'
    r'fee|fees|charge|details?|about|what is|whats|what\'s|tell me|info|information|do|need|want|schedule)\b')
MEDICINE_INTENT_RE = re.compile(
    r'\b(medicine|medicines|medication|tablet|tablets|tab|capsule|capsules|cap|syrup|drug|drugs|mg|ml|dose|'
    r'dosage|side effects?|uses?|used for|what is|whats|what\'s|about|tell me|details?|info|information|price|'
    r'cost|order|buy|purchase|generic|brand|cream|ointment|inhaler|injection|drops?)\b')
BOOKING_RE = re.compile(r'\b(book|booking|appointment|appointments|schedule|consult|consultation|visit|see a|see an|meet)\b')
LIST_RE = re.compile(r'\b(find|show|list|looking for|available|need an?|want an?|search)\b')

NAME_STOP = {
    'on', 'for', 'at', 'in', 'tomorrow', 'today', 'tonight', 'next', 'this', 'please', 'pls', 'plz',
    'appointment', 'appointments', 'schedule', 'schedules', 'slot', 'slots', 'details', 'detail',
    'profile', 'info', 'information', 'available', 'availability', 'now', 'asap', 'book', 'booking',
    'and', 'to', 'is', 'are', 'fee', 'fees', 'time', 'timing', 'timings', 'chamber', 'visit',
    'consultation', 'who', 'which', 'list', 'lists', 'near', 'me', 'specialist', 'specialists',
    'doctor', 'doctors', 'dr', 'with', 'from', 'about', 'of', 'it', 'his', 'her', 'their', 'when',
    'where', 'can', 'could', 'i', 'want', 'need', 'id', 'number', 'no', 'contact', 'phone',
    'should', 'would', 'will', 'do', 'does', 'did', 'you', 'we', 'was', 'be', 'mean', 'means', 'say', 'says',
    'said', 'told', 'prescribed', 'recommend', 'recommended', 'gave', 'give', 'suggest', 'suggested', 'check',
    'checked', 'nearby', 'test', 'tests', 'lab', 'labs', 'checkup', 'report', 'reports', 'show', 'find', 'get',
}
LEADING_FILLER = {'a', 'an', 'the', 'my', 'our', 'any', 'some', 'good', 'best', 'top'}
TITLE_WORDS = {'dr', 'doctor', 'prof', 'professor', 'assoc', 'asst', 'associate', 'assistant', 'mr', 'mrs', 'ms', 'md'}

# Common names and abbreviations for the seeded lab tests (keyed by LabTest.code).
TEST_ALIASES = {
    'cbc': ['cbc', 'complete blood count', 'full blood count', 'blood count', 'hemogram', 'haemogram', 'platelet', 'platelets', 'platelet count', 'thrombocyte', 'thrombocytes', 'hemoglobin', 'haemoglobin', 'hb', 'hgb', 'wbc', 'white blood cell', 'white blood cells', 'white blood cell count', 'rbc', 'red blood cell', 'red blood cells', 'red blood cell count', 'hematocrit', 'haematocrit', 'mcv', 'mch', 'mchc', 'rdw', 'neutrophil', 'lymphocyte', 'mpv'],
    'glucose': ['blood glucose', 'glucose', 'blood sugar', 'sugar test', 'fbs', 'fasting sugar',
                'fasting blood sugar', 'fasting blood glucose'],
    'lipid': ['lipid profile', 'lipid', 'cholesterol', 'cholesterol test', 'triglyceride', 'triglycerides', 'hdl', 'ldl', 'hdl cholesterol', 'ldl cholesterol', 'total cholesterol'],
    'hba1c': ['hba1c', 'hb a1c', 'a1c', 'glycated hemoglobin', 'glycosylated hemoglobin'],
    'thyroid': ['thyroid profile', 'thyroid', 'thyroid test', 'tsh', 't3', 't4', 'ft4', 'ft3'],
    'urine': ['urine re', 'urine r e', 'urine routine', 'urine test', 'urine examination', 'urinalysis'],
    'xray': ['x ray', 'xray', 'chest x ray', 'chest xray', 'cxr', 'x ray chest'],
    'ecg': ['ecg', 'ekg', 'electrocardiogram', 'electrocardiography'],
}


def words_of(text):
    """Lowercase words with punctuation removed ("Dr. Jaima!" -> ['dr', 'jaima'])."""
    text = str(text or '').casefold().replace('’', "'")
    for bn, en in {'প্লেটলেট': 'platelet', 'প্লাটিলেট': 'platelet', 'সিবিসি': 'cbc',
                   'হিমোগ্লোবিন': 'hemoglobin', 'রক্তের সুগার': 'blood sugar',
                   'থাইরয়েড': 'thyroid', 'থাইরয়েড': 'thyroid', 'কোলেস্টেরল': 'cholesterol',
                   'ইসিজি': 'ecg', 'এক্সরে': 'xray', 'এক্স-রে': 'xray'}.items():
        text = text.replace(bn, ' ' + en + ' ')

    text = re.sub(r"(?<=\w)'s\b", '', text)
    return re.findall(r'[a-z0-9]+', text)


def spaced(text):
    return ' ' + ' '.join(words_of(text)) + ' '


def compact(text):
    return ''.join(words_of(text))


def money(value):
    if value is None:
        return None
    value = Decimal(value)
    return f'{value:.0f}' if value == value.to_integral() else f'{value:.2f}'


# ---------------------------------------------------------------- doctors

def doctor_words(name):
    words = words_of(name)
    while words and words[0] in TITLE_WORDS:
        words = words[1:]
    return words or words_of(name)


def _clean_name(tokens):
    tokens = list(tokens)
    while tokens and tokens[0] in LEADING_FILLER:
        tokens = tokens[1:]
    name = []
    for token in tokens:
        if token in NAME_STOP or token.isdigit():
            break
        name.append(token)
        if len(name) == 4:
            break
    return name


def doctor_name_request(text):
    """Return (name_words, explicit_doctor_word, booking_intent) for a typed message."""
    words = words_of(text)
    booking = bool(BOOKING_RE.search(' '.join(words)))
    for i, word in enumerate(words):
        if word in ('dr', 'doctor', 'docter', 'doc', 'drs', 'doctors'):
            rest = words[i + 1:]
            if rest[:1] == ['id'] or (rest[:1] and rest[0].isdigit()):
                return [], True, booking
            name = _clean_name(rest)
            if name:
                return name, True, booking
    joined = ' '.join(words)
    match = re.search(r'\b(?:appointment|consultation|meeting|book|booking|see|consult|visit)\s+'
                      r'(?:an?\s+)?(?:appointment\s+)?(?:with|for)\s+(.+)$', joined)
    if not match:
        match = re.search(r'\bbook(?:\s+an?)?\s+appointment\s+(.+)$', joined)
    if match:
        name = _clean_name(match.group(1).split())
        if name:
            return name, False, True
    return [], any(w in ('dr', 'doctor', 'doctors', 'docter', 'doc') for w in words), booking


def doctor_id_request(text):
    match = re.search(r'\b(?:dr|doctor|doc)\s+(?:id\s*)?(\d+)\b', ' '.join(words_of(text)))
    return int(match.group(1)) if match else None


def active_specialties():
    return list(Doctor.objects.filter(is_active=True).values_list('specialty', flat=True).distinct().order_by('specialty'))


def specialty_in(text, specialties=None):
    """A catalogue specialty mentioned in the text, e.g. 'cardiologists' -> 'Cardiologist'."""
    query = spaced(text)
    best = None
    for name in specialties if specialties is not None else active_specialties():
        key = ' '.join(words_of(name))
        if not key:
            continue
        variants = {key, key + 's', key + 'es'}
        if key.endswith('ist'):
            variants.add(key[:-3] + 'y')          # cardiologist -> cardiology
        if key.endswith('ian'):
            variants.add(key[:-3] + 'ics')       # pediatrician -> pediatrics
        if any(f' {v} ' in query for v in variants) and (best is None or len(key) > len(best[1])):
            best = (name, key)
    return best[0] if best else None


def _name_score(query_words, doctor):
    target = doctor_words(doctor.full_name)
    if not target or not query_words:
        return 0.0
    whole = difflib.SequenceMatcher(None, ' '.join(query_words), ' '.join(target)).ratio()
    per_word = [max(difflib.SequenceMatcher(None, q, t).ratio() for t in target) for q in query_words]
    return max(whole, sum(per_word) / len(per_word))


def find_doctors_by_name(name_words):
    """(exact_or_partial_matches, closest_suggestions)."""
    name_words = doctor_words(' '.join(name_words))
    if not name_words:
        return [], []
    doctors = list(Doctor.objects.filter(is_active=True))
    wanted = ' '.join(name_words)
    exact = [d for d in doctors if ' '.join(doctor_words(d.full_name)) == wanted]
    if exact:
        return exact, []

    def covers(doctor):
        target = doctor_words(doctor.full_name)
        return all(any(t == q or (len(q) >= 3 and t.startswith(q)) for t in target) for q in name_words)

    partial = [d for d in doctors if covers(d)]
    if partial:
        partial.sort(key=lambda d: (-(d.rating or 0), -d.rating_count, d.pk))
        return partial, []
    scored = sorted(((round(_name_score(name_words, d), 3), d) for d in doctors),
                    key=lambda pair: (-pair[0], -(pair[1].rating or 0), pair[1].pk))
    return [], [d for score, d in scored if score >= 0.72][:5]


def doctor_summary(doctor):
    rating = f'★ {doctor.rating} ({doctor.rating_count} reviews)' if doctor.rating is not None else 'Not rated yet'
    lines = [doctor.full_name, f'{doctor.specialty}' + (f' • {doctor.qualifications}' if doctor.qualifications else '')]
    if doctor.hospital:
        lines.append(f'Hospital: {doctor.hospital}')
    lines.append(f'Experience: {doctor.experience_years} years')
    lines.append(f'Consultation fee: ৳{money(doctor.consultation_fee)}')
    lines.append(f'Rating: {rating}')
    return '\n'.join(lines)


def doctor_detail_reply(doctor, available_slots, plain, intro=None):
    slots = available_slots(doctor.pk)
    text = (intro + '\n\n' if intro else '') + doctor_summary(doctor)
    if slots:
        text += ('\n\nTap “Book appointment” to open the full booking page, or choose a schedule below '
                 'or say its weekday, time and consultation mode.')
        return plain(text, {'doctor_profile': doctor.pk, 'show_slots': doctor.pk,
                            'slot_ids': [s['id'] for s in slots], 'specialty': doctor.specialty})
    text += f'\n\n{doctor.full_name} has no free consultation slots right now.'
    return plain(text, {'doctor_profile': doctor.pk, 'offer_doctors': doctor.specialty})


def doctor_matches_reply(doctors, plain, message):
    lines = [f'{i}. {d.full_name} — {d.specialty}' + (f', {d.hospital}' if d.hospital else '')
             for i, d in enumerate(doctors, start=1)]
    return plain(message + '\n\n' + '\n'.join(lines) +
                 '\n\nTap a doctor or type “doctor 1” (or another list number) to see details and book.',
                 {'doctor_matches': [d.pk for d in doctors]})


# ---------------------------------------------------------------- lab tests

def _test_aliases(test):
    aliases = {' '.join(words_of(test.name)), ' '.join(words_of(re.sub(r'\(.*?\)', ' ', test.name))),
               ' '.join(words_of(test.code))}
    for inside in re.findall(r'\(([^)]*)\)', test.name):
        for part in re.split(r'[,/]', inside):
            aliases.add(' '.join(words_of(part)))
    aliases.update(TEST_ALIASES.get(test.code, []))
    return {a for a in aliases if a and (len(a) >= 3 or a in ('t3', 't4', 'hb'))}


def tests_in(text):
    query = spaced(text)
    candidates = []
    for test in LabTest.objects.filter(active=True).order_by('id'):
        for alias in _test_aliases(test):
            for match in re.finditer(r'(?<!\w)' + re.escape(alias) + r'(?!\w)', query):
                candidates.append((match.start(), match.end(), test))
    # Prefer a complete test name over a component inside it (e.g. HbA1c / glycated hemoglobin).
    scores = {}
    for start, end, test in candidates:
        if any(other.pk != test.pk and a <= start and b >= end and b-a > end-start for a,b,other in candidates):
            continue
        prior = scores.get(test.pk, (0, test))
        scores[test.pk] = (max(prior[0], end-start), test)
    return [t for _, t in sorted(scores.values(), key=lambda x: (-x[0], x[1].pk))][:3]


def closest_tests(text, limit=5):
    query = [w for w in words_of(text) if w not in ('test', 'tests', 'lab', 'labs', 'i', 'want', 'need', 'to', 'do',
                                                    'a', 'the', 'book', 'please', 'for', 'my', 'add', 'cart')]
    if not query:
        return []
    joined = ' '.join(query)
    scored = []
    for test in LabTest.objects.filter(active=True):
        score = max(difflib.SequenceMatcher(None, joined, alias).ratio() for alias in _test_aliases(test))
        scored.append((score, test))
    scored.sort(key=lambda pair: -pair[0])
    return [t for score, t in scored if score >= 0.72][:limit]


def test_payload(test):
    stats = test.offerings.filter(active=True, center__active=True).aggregate(
        min_fee=Min('fee'), max_fee=Max('fee'), centers=Count('id'),
        home=Count('id', filter=Q(home_collection=True)))
    return {
        'id': test.pk, 'name': test.name, 'code': test.code, 'category': test.category,
        'sample_type': test.sample_type, 'description': test.description, 'preparation': test.preparation,
        'report_hours': test.report_hours, 'min_fee': money(stats['min_fee']), 'max_fee': money(stats['max_fee']),
        'centers': stats['centers'], 'home_collection': bool(stats['home']),
    }


def test_text(payload):
    lines = [payload['name'], f"Category: {payload['category']} • Sample: {payload['sample_type']}"]
    if payload['description']:
        lines.append(payload['description'])
    if payload['preparation']:
        lines.append(f"Preparation: {payload['preparation']}")
    if payload['report_hours']:
        lines.append(f"Report time: about {payload['report_hours']} hours")
    if payload['min_fee'] is None:
        lines.append('No diagnostic center currently offers this test in CareLink.')
    else:
        fee = f"৳{payload['min_fee']}" if payload['min_fee'] == payload['max_fee'] else f"৳{payload['min_fee']} – ৳{payload['max_fee']}"
        lines.append(f"Price: {fee} at {payload['centers']} diagnostic center(s)"
                     + (' • Home sample collection available' if payload['home_collection'] else ''))
    return '\n'.join(lines)


def lab_tests_reply(tests, plain, intro=None):
    payloads = [test_payload(t) for t in tests]
    bookable = any(p['min_fee'] is not None for p in payloads)
    text = (intro + '\n\n' if intro else '') + '\n\n'.join(test_text(p) for p in payloads)
    if bookable:
        text += '\n\nSay or type “add”, or use “Add to lab cart” to choose a diagnostic center and schedule.'
    return plain(text, {'lab_tests': payloads})


# ---------------------------------------------------------------- medicines

def _brand(name):
    words = words_of(name)
    brand = []
    for word in words:
        if word[0].isdigit():
            break
        brand.append(word)
    return ' '.join(brand or words)


def medicines_in(text, require_intent):
    query = spaced(text)
    intent = bool(MEDICINE_INTENT_RE.search(query))
    rows = []
    for med in Medicine.objects.select_related('category').order_by('name'):
        words = words_of(med.name)
        full = ' '.join(words)
        brand = _brand(med.name)
        generic = ' '.join(words_of(med.generic_name))
        with_strength = ' '.join(words[:2]) if len(words) > 1 and words[1][0].isdigit() else None
        risky = len(brand) <= 3
        if f' {full} ' in query or (with_strength and f' {with_strength} ' in query):
            rows.append((3000 + len(full), med))
        elif brand and f' {brand} ' in query and (intent or not risky or not require_intent):
            rows.append((2000 + len(brand), med))
        elif generic and len(generic) >= 5 and f' {generic} ' in query:
            rows.append((1000, med))
    if not rows:
        return []
    best = max(score for score, _ in rows)
    return [m for score, m in rows if score == best][:3]


def catalogue_medicines_in(text):
    """Fallback to the imported Bangladeshi medicine catalogue (details only)."""
    from medication.models import CatalogueMedicine
    words = [w for w in words_of(text) if len(w) >= 3]
    grams = {' '.join(words[i:i + n]) for n in (1, 2, 3) for i in range(len(words) - n + 1)}
    grams -= {'what', 'about', 'tell', 'medicine', 'tablet', 'syrup', 'capsule', 'details', 'price', 'the', 'and',
              'uses', 'use', 'dose', 'dosage', 'side', 'effects', 'information', 'info', 'drug', 'cream', 'order',
              'buy', 'need', 'want', 'can', 'for', 'this', 'that', 'with', 'how', 'take', 'please'}
    if not grams:
        return []
    rows = list(CatalogueMedicine.objects.annotate(lower=Lower('brand_name')).filter(lower__in=grams)
                .order_by('brand_name', 'strength')[:4])
    return rows


def medicine_payload(med):
    return {
        'id': med.pk, 'name': med.name, 'generic_name': med.generic_name, 'dosage_form': med.dosage_form,
        'manufacturer': med.manufacturer, 'used_for': med.used_for, 'category': getattr(med.category, 'name', ''),
        'requires_prescription': med.requires_prescription, 'price': money(med.price), 'in_stock': med.in_stock,
        'image': med.image.url if med.image else None, 'source': 'carelink',
    }


def catalogue_payload(row):
    return {
        'id': None, 'name': f'{row.brand_name} {row.strength}'.strip(), 'generic_name': row.generic,
        'dosage_form': row.dosage_form, 'manufacturer': row.manufacturer, 'used_for': '', 'category': '',
        'requires_prescription': True, 'price': None, 'in_stock': False, 'image': None, 'source': 'catalogue',
    }


def medicine_text(med):
    lines = [f'{med.name} ({med.generic_name})' if med.generic_name else med.name]
    meta = [x for x in (med.dosage_form, med.manufacturer) if x]
    if meta:
        lines.append(' • '.join(meta))
    if med.used_for:
        lines.append(f'Commonly used for: {med.used_for}')
    if med.overview:
        overview = med.overview.strip()
        lines.append(overview if len(overview) <= 320 else overview[:317].rsplit(' ', 1)[0] + '…')
    safety = [s.strip(' •-') for s in (med.usage_safety or '').splitlines() if s.strip()]
    if safety:
        lines.append('Safety: ' + '; '.join(safety[:3]))
    lines.append(f"Price: ৳{money(med.price)} • {'In stock' if med.in_stock else 'Out of stock'}"
                 + (' • Prescription medicine' if med.requires_prescription else ''))
    return '\n'.join(lines)


def catalogue_text(row):
    lines = [f'{row.brand_name} {row.strength}'.strip() + (f' ({row.generic})' if row.generic else '')]
    meta = [x for x in (row.dosage_form, row.manufacturer) if x]
    if meta:
        lines.append(' • '.join(meta))
    return '\n'.join(lines)


def medicine_reply(meds, plain, catalogue_rows=None):
    if meds:
        body = '\n\n'.join(medicine_text(m) for m in meds)
        payloads = [medicine_payload(m) for m in meds]
    else:
        body = ('This medicine is listed in the Bangladeshi medicine reference catalogue but is not sold in the '
                'CareLink pharmacy:\n\n' + '\n\n'.join(catalogue_text(r) for r in catalogue_rows))
        payloads = [catalogue_payload(r) for r in catalogue_rows]
    text = (body + '\n\nThis is general information, not medical advice. Ask your doctor or pharmacist how it '
            'applies to you.\n\n' + PRESCRIPTION_NOTICE)
    return plain(text, {'medicine_info': payloads, 'prescription_required': True})


# ---------------------------------------------------------------- entry points

def lookup_reply(query, plain, available_slots, doctor_list):
    """Database answer for a typed doctor/test/medicine request, or None for the main AI."""
    text = ' '.join(words_of(query))
    if not text or EMERGENCY_RE.search(text):
        return None
    symptomish = bool(SYMPTOM_RE.search(text))
    interpretive = bool(INTERPRET_RE.search(text))
    word_count = len(text.split())
    specialties = active_specialties()

    # 1) Doctors: "dr jaima", "book appointment with doctor rahman", "doctor id 4".
    doctor_id = doctor_id_request(text)
    if doctor_id is not None:
        doctor = Doctor.objects.filter(pk=doctor_id, is_active=True).first()
        if doctor:
            return doctor_detail_reply(doctor, available_slots, plain)
    name_words, explicit, booking = doctor_name_request(text)
    named_specialty = specialty_in(text, specialties)
    if name_words:
        named = ' '.join(name_words)
        # "book appointment for cbc" or "appointment with a cardiologist" is not a doctor's name.
        if specialty_in(named, specialties) or (not explicit and (tests_in(named) or medicines_in(named, False))):
            name_words = []
    # A bare full name may select a real doctor, but don't turn normal greetings or symptoms into name searches.
    if not name_words and not explicit and not symptomish and not interpretive and not named_specialty and 2 <= word_count <= 5:
        candidate = doctor_words(query)
        if candidate and any(' '.join(doctor_words(d.full_name)) == ' '.join(candidate)
                             for d in Doctor.objects.filter(is_active=True).only('full_name')):
            name_words = candidate
    if name_words and (not symptomish or (explicit and booking)):
        exact, suggestions = find_doctors_by_name(name_words)
        shown = ' '.join(w.capitalize() for w in name_words)
        if len(exact) == 1:
            return doctor_detail_reply(exact[0], available_slots, plain)
        if exact:
            return doctor_matches_reply(exact[:6], plain, f'I found {len(exact)} doctors matching “{shown}”.')
        if suggestions:
            return doctor_matches_reply(
                suggestions, plain,
                f'I could not find a doctor named “{shown}” in CareLink. These doctors have the closest names:')
        return plain(f'I could not find a doctor named “{shown}” or a close name match. Please try another spelling or choose a specialty.', {'specialties': specialties[:12]})
    if named_specialty and not symptomish and (booking or explicit or LIST_RE.search(text) or word_count <= 3):
        return doctor_list(named_specialty)
    if (booking and (explicit or 'appointment' in text) and not symptomish and not interpretive
            and not tests_in(text) and specialties):
        return plain('Which doctor would you like to book? Type the doctor’s name (for example “dr Rahman”) '
                     'or choose a specialty below. For a lab test, type the test name, such as “CBC”.',
                     {'specialties': specialties[:12]})

    # 2) Lab tests: "cbc", "I want to do a lipid profile", "price of thyroid test".
    tests = tests_in(text)
    has_test_word = bool(re.search(r'\b(test|tests|lab|labs)\b', text))
    routine_measurement = bool(re.search(r'\b(?:test|check|measure|screen)\b', text)) and not re.search(r'\b(?:low|high|result|report|abnormal|positive|negative|mean|interpret)\b', text)
    if tests and (not interpretive or routine_measurement) and not symptomish and (TEST_INTENT_RE.search(text) or routine_measurement or word_count <= 5):
        intro = None
        if any(t.code == 'cbc' for t in tests) and re.search(r'\b(?:platelets?|platelet count|wbc|rbc|hemoglobin|haemoglobin|hb|hgb|hematocrit|mcv|mch|mchc|rdw|mpv)\b', text):
            intro = 'A Complete Blood Count (CBC) includes measurements of blood cells such as platelets, white and red blood cells, and hemoglobin. Here is the CBC option available in CareLink.'
        return lab_tests_reply(tests, plain, intro=intro)
    if not tests and has_test_word and not symptomish and not interpretive:
        close = closest_tests(text)
        if close:
            return lab_tests_reply(close, plain, intro='I could not find that exact test. These are the closest tests in CareLink:')

    # 3) Medicines: details only, never an order.
    if not symptomish and not interpretive:
        meds = medicines_in(text, require_intent=word_count > 2)
        if meds and (MEDICINE_INTENT_RE.search(text) or word_count <= 4):
            return medicine_reply(meds, plain)
        if MEDICINE_INTENT_RE.search(text) and re.search(r'\b(medicine|tablet|tab|capsule|syrup|drug|about|what is)\b', text):
            rows = catalogue_medicines_in(text)
            if rows:
                return medicine_reply([], plain, rows)
    return None


def attach_cards(result, query):
    """Add test / medicine cards to a Gemini answer when the patient named them (e.g. report questions)."""
    text = ' '.join(words_of(query))
    if not text or EMERGENCY_RE.search(text):
        return result
    actions = result.setdefault('actions', {})
    if 'lab_tests' not in actions:
        tests = tests_in(text)
        if tests:
            actions['lab_tests'] = [test_payload(t) for t in tests]
    if 'medicine_info' not in actions:
        meds = medicines_in(text, require_intent=True)
        if meds:
            actions['medicine_info'] = [medicine_payload(m) for m in meds]
            actions['prescription_required'] = True
            if PRESCRIPTION_NOTICE not in result.get('reply', ''):
                result['reply'] = result.get('reply', '').rstrip() + '\n\n' + PRESCRIPTION_NOTICE
    return result
