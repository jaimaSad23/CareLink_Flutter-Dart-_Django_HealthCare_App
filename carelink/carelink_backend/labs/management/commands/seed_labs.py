from datetime import datetime, time, timedelta, timezone as tz
from decimal import Decimal
from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone
from labs.models import LabTest, DiagnosticCenter, LabOffering, LabSlot

DHAKA = tz(timedelta(hours=6))
# Catalogue names, categories and prices transcribed from the supplied prototype.
TESTS = [
    ('cbc','Complete Blood Count (CBC)','Blood Tests','Blood Sample',500),
    ('glucose','Blood Glucose (Fasting)','Diabetes','Blood Sample',300),
    ('lipid','Lipid Profile','Blood Tests','Blood Sample',900),
    ('hba1c','HbA1c','Diabetes','Blood Sample',700),
    ('thyroid','Thyroid Profile (TSH, T3, T4)','Blood Tests','Blood Sample',800),
    ('urine','Urine R/E','Urine Sample','Urine Sample',250),
    ('xray','X-Ray Chest (PA View)','Imaging','Imaging Test',600),
    ('ecg','ECG','Heart Tests','Cardiac Test',500),
]
CENTERS = [
    ('ibn-sina','Ibn Sina Diagnostic Center','Dhanmondi, Dhaka'),
    ('labaid','Labaid Diagnostics','Dhanmondi, Dhaka'),
    ('popular','Popular Diagnostic Center (PDC)','Shyamoli, Dhaka'),
    ('square','Square Diagnostic Center','Panthapath, Dhaka'),
    ('united','United Diagnostic Center (UDC)','Gulshan, Dhaka'),
    ('medinova','Medinova Diagnostic Center','Malibag, Dhaka'),
]


class Command(BaseCommand):
    help = 'Seed sample prototype lab catalogue and upcoming demonstration slots. Does not overwrite existing records.'

    @transaction.atomic
    def handle(self, *args, **options):
        self.stdout.write('Preparing sample lab catalogue...')
        now = timezone.now().astimezone(DHAKA)
        dates = [now.date()+timedelta(days=d) for d in range(1,15)]
        centers = []
        for code,name,address in CENTERS:
            center,_ = DiagnosticCenter.objects.get_or_create(code=code,defaults={'name':name,'address':address,'is_sample':True})
            if center.is_sample and center.active:
                centers.append(center)
        self.stdout.write(f'{len(centers)} sample centers ready.')
        pending_slots = []
        for code,name,category,sample,fee in TESTS:
            defaults = {'name':name,'category':category,'sample_type':sample,
                        'description':'Confirm the test and preparation with your diagnostic center.',
                        'preparation':'Confirm any fasting or other preparation with the selected center before your visit.'}
            if code=='cbc':
                defaults.update(report_hours=24,description='A CBC measures blood components, including hemoglobin, white blood cells and platelets.',preparation='No fasting is normally required for CBC alone. Follow the instructions of your clinician or center.')
            test,_ = LabTest.objects.get_or_create(code=code,defaults=defaults)
            for center in centers:
                offering,_ = LabOffering.objects.get_or_create(test=test,center=center,defaults={'fee':Decimal(fee),'home_collection':sample=='Blood Sample','home_fee':Decimal('0')})
                if not offering.active or not test.active:
                    continue
                # Same demo times for each sample offering; not actual center availability.
                for day in dates:
                    for hour,minute in [(9,0),(10,30),(13,0),(16,0)]:
                        pending_slots.append(LabSlot(
                            offering=offering,
                            starts_at=datetime.combine(day,time(hour,minute),tzinfo=DHAKA),
                            capacity=4,
                        ))
            self.stdout.write(f'Prepared: {name}')
        total = len(pending_slots)
        self.stdout.write(f'Seeding {total} candidate slots in batches...')
        for start in range(0, total, 500):
            batch = pending_slots[start:start+500]
            LabSlot.objects.bulk_create(batch, batch_size=500, ignore_conflicts=True)
            self.stdout.write(f'Processed {min(start+500,total)}/{total} slots.')
        self.stdout.write(self.style.SUCCESS(f'Sample catalogue ready: {len(TESTS)} test definitions, {len(centers)} sample centers; {total} candidate slots processed (existing slots skipped). Existing bookings and prices preserved.'))
