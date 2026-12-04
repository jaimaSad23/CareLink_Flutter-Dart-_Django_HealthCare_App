import re
from doctors.models import Doctor
from medicines.models import Medicine
from labs.models import LabTest


def normalized(value):
    return re.sub(r'[^a-z0-9]+', '', str(value).casefold())


def medicine_key(value):
    # Keep decimal points, slashes, hyphens and all strength characters.
    return re.sub(r'\s+', '', str(value).casefold())


def plain(reply, actions=None):
    return {'reply': reply, 'doctor_recommendation': None, 'medicines': None, 'actions': actions or {}}


def direct_reply(query, image, previous):
    if image:
        return None
    text = re.sub(r'[^\w\s]', '', query.casefold()).strip()
    if text in {'hi','hey','hello','good morning','good evening','good afternoon','assalamu alaikum','thanks','thank you'}:
        return plain('Hello! How can I assist you with your health today?')
    if text in {'i feel sick','i feel unwell','i am not feeling well','i dont feel well','feeling not well','not feeling well','feeling sick','i am sick','i feel bad','i am unwell','im not feeling well','im feeling sick','im feeling unwell','i dont feel good','i am feeling unwell'}:
        return plain('I am sorry you are feeling unwell. Can you describe your symptoms, how long they have been present, and how severe they are?')
    if previous and (previous.actions or {}).get('offer_doctors'):
        specialty = previous.actions['offer_doctors']
        if text in {'yes','yes please','sure','show doctors','show me the doctors','show list','yes show doctors','show specialists'}:
            return plain('Here are available doctors in the requested specialty. Select a doctor to view their schedule and book a consultation.', {'show_doctors': specialty})
        if text in {'no','no thanks','not now'}:
            return plain('Of course. How else can I help with your health?')
    return None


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


def prepare_actions(result, image):
    actions = {}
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
    else:
        result['medicines'] = None
    result['actions'] = actions
    result.pop('tests',None)
    result.pop('intent',None)
    return result
