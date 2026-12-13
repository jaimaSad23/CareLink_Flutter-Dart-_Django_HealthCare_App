"""Understands natural (typed or spoken) replies to the options the assistant showed.

Patients rarely type "doctor 2". They say "the second one", "number two please",
"yes show me", "book the Saturday 5 pm one", "Anita" or "দ্বিতীয়টা". These helpers
turn such replies into the exact list positions the action flow already handles.
"""
import difflib
import re

ORDINALS = {
    'first': 1, '1st': 1, 'second': 2, '2nd': 2, 'third': 3, '3rd': 3, 'fourth': 4, '4th': 4,
    'fifth': 5, '5th': 5, 'sixth': 6, '6th': 6, 'seventh': 7, '7th': 7, 'eighth': 8, '8th': 8,
    'ninth': 9, '9th': 9, 'tenth': 10, '10th': 10,
    'one': 1, 'two': 2, 'to': 2, 'too': 2, 'three': 3, 'tree': 3, 'four': 4, 'for': 4, 'five': 5,
    'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12,
    # Bangla
    'প্রথম': 1, 'প্রথমটা': 1, 'প্রথমটি': 1, 'দ্বিতীয়': 2, 'দ্বিতীয়টা': 2, 'দ্বিতীয়টি': 2,
    'তৃতীয়': 3, 'তৃতীয়টা': 3, 'তৃতীয়টি': 3, 'চতুর্থ': 4, 'চতুর্থটা': 4, 'পঞ্চম': 5, 'পঞ্চমটা': 5,
    'এক': 1, 'একটা': 1, 'দুই': 2, 'দুইটা': 2, 'তিন': 3, 'চার': 4, 'পাঁচ': 5,
}
# Words that may only be read as numbers when a selection word is present
# ("for", "to" and "too" are ordinary English words).
WEAK_NUMBERS = {'to', 'too', 'for', 'tree', 'one'}
BANGLA_DIGITS = str.maketrans('০১২৩৪৫৬৭৮৯', '0123456789')

SELECT_CUES = {
    'option', 'number', 'no', 'num', 'choice', 'doctor', 'dr', 'slot', 'schedule', 'time', 'timing', 'pick',
    'choose', 'select', 'book', 'take', 'want', 'go', 'with', 'one', 'item', 'list', 'test', 'specialty',
    'nombor', 'নম্বর', 'টা', 'টি',
}
YES = re.compile(
    r"^(?:yes|yeah|yea|yep|yup|ya|sure|ok|okay|alright|all right|of course|please do|do it|go ahead|"
    r"sounds good|that works|fine|correct|right|absolutely|definitely|haan|ha|hae|ji|jee|"
    r"হ্যাঁ|হ্যা|হুম|জি|জ্বি|ঠিক আছে|আচ্ছা|অবশ্যই)(?=\s|$)")
NO = re.compile(r"^(?:no|nope|nah|not now|no thanks|no thank you|maybe later|later|cancel|না|থাক|এখন না)(?=\s|$)")
SHOW = re.compile(r'\b(?:show|list|see|view|display|give|tell|which|who|options?|doctors?|specialists?|them|দেখাও|দেখান)\b')
BOOK = re.compile(r'\b(?:book|confirm|proceed|continue|pay|payment|reserve|finali[sz]e|বুক|নিশ্চিত)\b')
CHANGE = re.compile(r'\b(?:change|another|different|other|switch)\b.*\b(?:time|slot|schedule|day)\b')
SYMPTOMISH = re.compile(r'\b(?:days?|weeks?|months?|years?|mg|ml|times|pain|fever|ache|since|ago|old)\b')

WEEKDAYS = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday']
BANGLA_DAYS = {'সোমবার': 'monday', 'মঙ্গলবার': 'tuesday', 'বুধবার': 'wednesday', 'বৃহস্পতিবার': 'thursday',
               'শুক্রবার': 'friday', 'শনিবার': 'saturday', 'রবিবার': 'sunday'}


def clean(text):
    text = str(text or '').casefold().replace('’', "'").translate(BANGLA_DIGITS)
    # Only strip punctuation: Bangla vowel signs are not "word" characters.
    text = re.sub(r'[.,!?;"()\[\]{}<>/\\|*~`@$%^&=_\-।]+', ' ', text)
    return ' '.join(text.split())


def words(text):
    return clean(text).split()


def is_yes(text):
    t = clean(text)
    return bool(YES.match(t)) and not NO.match(t) and len(t.split()) <= 8


def is_no(text):
    return bool(NO.match(clean(text))) and len(clean(text).split()) <= 6


def wants_list(text):
    """"yes", "show me", "yes please show the doctors", "who are they"."""
    t = clean(text)
    if is_no(t) or re.search(r'\b(?:why|how|what|better|best|difference|cost|fee|price)\b', t):
        return False
    return is_yes(t) or (bool(SHOW.search(t)) and len(t.split()) <= 6)


def wants_booking(text):
    t = clean(text)
    return bool(BOOK.search(t)) or (is_yes(t) and len(t.split()) <= 5)


def wants_change(text):
    return bool(CHANGE.search(clean(text)))


def ordinal(text, count):
    """List position (1-based) named in a short reply, or None."""
    t = clean(text)
    # Clock times ("5 pm", "17:30", "at 9") are not list positions.
    t = re.sub(r'\b\d{1,2}(?::\d{2})?\s*(?:am|pm|a m|p m)\b|\b\d{1,2}:\d{2}\b|\bat \d{1,2}\b', ' ', t)
    t = ' '.join(t.split())
    tokens = t.split()
    if not tokens or len(tokens) > 9 or SYMPTOMISH.search(t):
        return None
    if re.search(r'\blast\b|শেষ', t):
        return count if count else None
    cue = any(tok in SELECT_CUES for tok in tokens) or len(tokens) <= 3
    strong, weak = [], []
    for tok in tokens:
        tok = tok.lstrip('#')
        if tok.isdigit():
            strong.append(int(tok))
        elif tok in ORDINALS:
            (weak if tok in WEAK_NUMBERS else strong).append(ORDINALS[tok])
    # Digits and real ordinals win over "for"/"to"/"one" ("for slot 2", "the second one").
    if not strong and weak:
        # "one", "to", "for" only count as numbers in bare replies like "option one",
        # not in "the evening one" or "go to Saturday".
        plain_words = SELECT_CUES | WEAK_NUMBERS | {'the', 'please', 'i', 'want', 'that', 'it'}
        if any(tok not in plain_words for tok in tokens):
            weak = []
    found = strong or weak
    if not found or not cue:
        return None
    n = found[0]
    return n if 1 <= n <= count else None


def by_name(text, names, min_score=0.82):
    """Index of the one option whose name best matches the reply ("Anita", "the Borhan one")."""
    t = words(text)
    if not t:
        return None
    stop = {'dr', 'doctor', 'prof', 'professor', 'the', 'one', 'with', 'book', 'choose', 'select', 'please',
            'want', 'i', 'see', 'show', 'md', 'and', 'take'}
    asked = [w for w in t if w not in stop and len(w) >= 3]
    if not asked:
        return None
    scores = []
    for i, name in enumerate(names):
        tokens = [w for w in words(name) if w not in stop and len(w) >= 3]
        best = 0.0
        for a in asked:
            for tok in tokens:
                best = max(best, difflib.SequenceMatcher(None, a, tok).ratio())
        scores.append((best, i))
    scores.sort(reverse=True)
    if scores and scores[0][0] >= min_score and (len(scores) == 1 or scores[0][0] - scores[1][0] >= 0.08):
        return scores[0][1]
    return None


def _hour_from(text):
    m = re.search(r'\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|a m|p m)?\b', text)
    if not m:
        return None
    hour = int(m.group(1))
    if hour > 23:
        return None
    mer = (m.group(3) or '').replace(' ', '')
    if mer == 'pm' and hour < 12:
        hour += 12
    if mer == 'am' and hour == 12:
        hour = 0
    if not mer and 1 <= hour <= 7:
        hour += 12  # "at 5" usually means 5 pm for consultations
    return hour, int(m.group(2) or 0)


def slot_by_time(text, slots):
    """Index of the slot matching a spoken weekday and/or time ("Saturday 5 pm", "the evening one")."""
    t = clean(text)
    for bn, en in BANGLA_DAYS.items():
        t = t.replace(bn, en)
    day = next((d for d in WEEKDAYS if d in t or d[:3] + ' ' in t + ' '), None)
    hm = _hour_from(t)
    part = next((p for p in ('morning', 'afternoon', 'evening', 'night') if p in t), None)
    if not (day or hm or part):
        return None
    mode = 'video' if re.search(r'\b(?:video|online)\b', t) else 'physical' if re.search(r'\b(?:physical|in person|clinic)\b', t) else None
    hits = []
    for i, s in enumerate(slots):
        if mode and s.get('consultation_type') and s['consultation_type'] != mode:
            continue
        sday = str(s.get('day_of_week', '')).casefold()
        sh, sm = (int(x) for x in str(s.get('start_time', '00:00'))[:5].split(':'))
        if day and sday != day:
            continue
        if hm and (sh, sm) != hm:
            continue
        if part == 'morning' and not sh < 12:
            continue
        if part == 'afternoon' and not 12 <= sh < 17:
            continue
        if part in ('evening', 'night') and not sh >= 17:
            continue
        hits.append(i)
    return hits[0] if len(hits) == 1 else None
