from datetime import timedelta, timezone
from django.db import migrations, models
import django.db.models.deletion

DHAKA = timezone(timedelta(hours=6))


def copy_weekly_schedules(apps, schema_editor):
    Slot = apps.get_model('labs', 'LabSlot')
    Weekly = apps.get_model('labs', 'LabWeeklySlot')
    db = schema_editor.connection.alias
    # The latest dated row for each offering/weekday/time supplies capacity
    # and active status. Do not alter any dated occurrence or booking.
    seen = set()
    batch = []
    for slot in Slot.objects.using(db).order_by('-starts_at', '-pk').iterator(chunk_size=1000):
        local = slot.starts_at.astimezone(DHAKA)
        key = (slot.offering_id, local.isoweekday(), local.time())
        if key in seen:
            continue
        seen.add(key)
        batch.append(Weekly(offering_id=key[0], day_of_week=key[1], start_time=key[2],
                            capacity=slot.capacity, active=slot.active))
        if len(batch) >= 500:
            Weekly.objects.using(db).bulk_create(batch, batch_size=500)
            batch.clear()
    if batch:
        Weekly.objects.using(db).bulk_create(batch, batch_size=500)


class Migration(migrations.Migration):
    dependencies = [('labs', '0003_patient_notification_read')]
    operations = [
        migrations.CreateModel(
            name='LabWeeklySlot',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('day_of_week', models.PositiveSmallIntegerField(choices=[(1,'Monday'),(2,'Tuesday'),(3,'Wednesday'),(4,'Thursday'),(5,'Friday'),(6,'Saturday'),(7,'Sunday')])),
                ('start_time', models.TimeField(help_text='Bangladesh local time (UTC+06:00).')),
                ('capacity', models.PositiveIntegerField(default=1)),
                ('active', models.BooleanField(default=True)),
                ('offering', models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name='weekly_slots', to='labs.laboffering')),
            ],
            options={
                'ordering': ['day_of_week', 'start_time'],
                'constraints': [
                    models.UniqueConstraint(fields=('offering','day_of_week','start_time'), name='lab_unique_weekly_slot'),
                    models.CheckConstraint(condition=models.Q(day_of_week__gte=1, day_of_week__lte=7), name='lab_valid_weekday'),
                    models.CheckConstraint(condition=models.Q(capacity__gte=1), name='lab_weekly_positive_capacity'),
                ],
            },
        ),
        migrations.RunPython(copy_weekly_schedules, migrations.RunPython.noop),
    ]
