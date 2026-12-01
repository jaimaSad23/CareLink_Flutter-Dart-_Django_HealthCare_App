from decimal import Decimal
from django.conf import settings
from django.core.validators import MinValueValidator, MaxValueValidator
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):
    initial = True
    dependencies = [migrations.swappable_dependency(settings.AUTH_USER_MODEL)]
    operations = [
        migrations.CreateModel(
            name='PatientHealthProfile',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('date_of_birth', models.DateField(blank=True, null=True)),
                ('height_cm', models.DecimalField(blank=True, decimal_places=2, max_digits=5, null=True,
                    validators=[MinValueValidator(Decimal('20')), MaxValueValidator(Decimal('300'))])),
                ('weight_kg', models.DecimalField(blank=True, decimal_places=2, max_digits=5, null=True,
                    validators=[MinValueValidator(Decimal('0.5')), MaxValueValidator(Decimal('700'))])),
                ('updated_at', models.DateTimeField(auto_now=True)),
                ('patient', models.OneToOneField(on_delete=django.db.models.deletion.CASCADE,
                    related_name='health_profile', to=settings.AUTH_USER_MODEL)),
            ],
        ),
    ]
