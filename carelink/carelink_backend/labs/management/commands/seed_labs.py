from datetime import time
from decimal import Decimal
from django.core.management.base import BaseCommand
from django.db import transaction
from labs.models import LabTest, DiagnosticCenter, LabOffering, LabWeeklySlot
# Initial catalogue and estimated fees; confirm with each center before use.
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
    help = 'Initialize the lab catalogue and proposed appointment slots. Existing records are preserved; center confirmation is required.'

    @transaction.atomic
    def handle(self, *args, **options):
        self.stdout.write('Preparing lab catalogue...')
        centers = []
        for code,name,address in CENTERS:
            center,_ = DiagnosticCenter.objects.get_or_create(code=code,defaults={'name':name,'address':address,'is_sample':True})
            if center.is_sample and center.active:
                centers.append(center)
        self.stdout.write(f'{len(centers)} centers ready.')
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
                # Do not add times to an already configured weekly schedule.
                if offering.weekly_slots.exists():
                    continue
                # Proposed appointment times require confirmation from the center.
                for weekday in range(1, 8):
                    for hour,minute in [(9,0),(10,30),(13,0),(16,0)]:
                        pending_slots.append(LabWeeklySlot(
                            offering=offering, day_of_week=weekday,
                            start_time=time(hour,minute), capacity=4,
                        ))
            self.stdout.write(f'Prepared: {name}')
        total = len(pending_slots)
        self.stdout.write(f'Seeding {total} candidate weekly slots in batches...')
        for start in range(0, total, 500):
            batch = pending_slots[start:start+500]
            LabWeeklySlot.objects.bulk_create(batch, batch_size=500, ignore_conflicts=True)
            self.stdout.write(f'Processed {min(start+500,total)}/{total} slots.')
        self.stdout.write(self.style.SUCCESS(f'Lab catalogue ready: {len(TESTS)} test definitions, {len(centers)} centers; {total} candidate weekly slots processed (existing slots skipped). Existing bookings and prices preserved.'))
