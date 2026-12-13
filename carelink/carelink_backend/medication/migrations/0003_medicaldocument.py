from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):
    dependencies = [('medication', '0002_remove_medidata_catalogue_source'),
                    migrations.swappable_dependency(settings.AUTH_USER_MODEL)]
    operations = [migrations.CreateModel(
        name='MedicalDocument',
        fields=[
            ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
            ('kind', models.CharField(choices=[('prescription', 'Prescription'), ('lab_report', 'Lab report'), ('unclassified', 'Unclassified document')], default='unclassified', max_length=16)),
            ('filename', models.CharField(max_length=255)),
            ('mime_type', models.CharField(max_length=32)),
            ('content', models.BinaryField(editable=False)),
            ('size_bytes', models.PositiveIntegerField()),
            ('created_at', models.DateTimeField(auto_now_add=True)),
            ('patient', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='medical_documents', to=settings.AUTH_USER_MODEL)),
            ('prescription', models.OneToOneField(blank=True, null=True, on_delete=django.db.models.deletion.CASCADE, related_name='original_document', to='medication.prescription')),
        ], options={'ordering': ['-created_at', '-pk'], 'indexes': [models.Index(fields=['patient', 'kind', '-created_at'], name='meddoc_patient_kind_idx')]})]
