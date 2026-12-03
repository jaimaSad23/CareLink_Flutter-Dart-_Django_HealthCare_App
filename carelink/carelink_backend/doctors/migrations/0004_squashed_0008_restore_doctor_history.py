"""Reconstructed replacement for the five missing doctor migrations.

The original migration names are from the existing database's django_migrations
records. Django recognizes this replacement as applied when all five are applied.
The operations below reconstruct the current model state from 0003; they are not
copies of the original historical operations.
"""
import django.db.models.deletion
from django.conf import settings
from django.db import migrations, models


def require_empty_legacy_slots(apps, schema_editor):
    """Do not silently discard historical dates in an older populated database."""
    slot = apps.get_model('doctors', 'DoctorSlot')
    if slot.objects.using(schema_editor.connection.alias).exists():
        raise RuntimeError(
            'Legacy dated doctor slots exist. Restore the original migrations '
            '0004 through 0008 or prepare a reviewed data migration before proceeding.'
        )


class Migration(migrations.Migration):
    replaces = [
        ('doctors', '0004_doctorslot_rating_doctorslot_rating_count'),
        ('doctors', '0005_remove_doctorslot_rating_and_more'),
        ('doctors', '0006_alter_doctorslot_options_and_more'),
        ('doctors', '0007_rename_appointment_primary_key'),
        ('doctors', '0008_alter_doctorslot_options_and_more'),
    ]
    dependencies = [('doctors', '0003_alter_doctor_photo_url')]
    operations = [
        migrations.RunPython(require_empty_legacy_slots, migrations.RunPython.noop),
        migrations.AddField(
            model_name='doctor', name='rating',
            field=models.DecimalField(max_digits=2, decimal_places=1, null=True, blank=True),
        ),
        migrations.AddField(
            model_name='doctor', name='rating_count',
            field=models.PositiveIntegerField(default=0),
        ),
        migrations.RemoveConstraint(model_name='doctorslot', name='unique_doctor_slot'),
        migrations.AlterModelOptions(name='doctorslot', options={'ordering': ['start_time']}),
        migrations.AddField(
            model_name='doctorslot', name='day_of_week',
            field=models.CharField(max_length=9, choices=[
                ('Monday', 'Monday'), ('Tuesday', 'Tuesday'),
                ('Wednesday', 'Wednesday'), ('Thursday', 'Thursday'),
                ('Friday', 'Friday'), ('Saturday', 'Saturday'), ('Sunday', 'Sunday'),
            ]),
        ),
        migrations.AddField(
            model_name='doctorslot', name='end_time',
            field=models.TimeField(null=True, blank=True),
        ),
        migrations.RemoveField(model_name='doctorslot', name='date'),
        migrations.AddConstraint(
            model_name='doctorslot', constraint=models.UniqueConstraint(
                fields=['doctor', 'day_of_week', 'start_time', 'consultation_type'],
                name='unique_doctor_weekly_slot',
            ),
        ),
        migrations.AlterField(
            model_name='appointment', name='id',
            field=models.BigAutoField(primary_key=True, db_column='appointment_id', serialize=False),
        ),
        migrations.AddField(
            model_name='appointment', name='doctor',
            field=models.ForeignKey(to='doctors.doctor', on_delete=django.db.models.deletion.PROTECT,
                                    related_name='appointments', null=True, blank=True),
        ),
        migrations.AddField(
            model_name='appointment', name='patient_card',
            field=models.JSONField(default=dict, blank=True),
        ),
    ]
