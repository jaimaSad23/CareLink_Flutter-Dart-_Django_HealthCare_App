from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):
    dependencies = [('patients', '0001_initial')]
    operations = [
        migrations.AddField(model_name='patienthealthprofile', name='phone_number', field=models.CharField(blank=True, max_length=20)),
        migrations.AddField(model_name='patienthealthprofile', name='gender', field=models.CharField(blank=True, max_length=24)),
        migrations.AddField(model_name='patienthealthprofile', name='blood_group', field=models.CharField(blank=True, max_length=8)),
        migrations.AddField(model_name='patienthealthprofile', name='consent_at', field=models.DateTimeField(blank=True, null=True)),
        migrations.AddField(model_name='patienthealthprofile', name='recovery_digest', field=models.CharField(blank=True, editable=False, max_length=64)),
        migrations.CreateModel(name='AccountSession', fields=[
            ('token_digest', models.CharField(editable=False, max_length=64, primary_key=True, serialize=False)),
            ('password_fingerprint', models.CharField(editable=False, max_length=64)),
            ('role', models.CharField(choices=[('patient', 'Patient'), ('admin', 'Admin')], max_length=8)),
            ('created_at', models.DateTimeField(auto_now_add=True)),
            ('expires_at', models.DateTimeField(db_index=True)),
            ('user', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='carelink_sessions', to=settings.AUTH_USER_MODEL)),
        ]),
        migrations.CreateModel(name='ReportDownloadTicket', fields=[
            ('token_digest', models.CharField(editable=False, max_length=64, primary_key=True, serialize=False)),
            ('booking_id', models.PositiveBigIntegerField()),
            ('expires_at', models.DateTimeField(db_index=True)),
            ('session', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, to='patients.accountsession')),
        ]),
    ]
