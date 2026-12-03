from decimal import Decimal
from django.conf import settings
from django.core.validators import MinValueValidator, MaxValueValidator
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):
    dependencies = [('patients', '0002_account_authentication'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]
    operations = [
        migrations.AddField(model_name='patienthealthprofile', name='profile_photo', field=models.BinaryField(blank=True, editable=False, null=True)),
        migrations.CreateModel(name='FamilyMember', fields=[
            ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
            ('full_name', models.CharField(max_length=150)),
            ('relationship', models.CharField(max_length=40)),
            ('date_of_birth', models.DateField(blank=True, null=True)),
            ('height_cm', models.DecimalField(blank=True, decimal_places=2, max_digits=5, null=True, validators=[MinValueValidator(Decimal('20')), MaxValueValidator(Decimal('300'))])),
            ('weight_kg', models.DecimalField(blank=True, decimal_places=2, max_digits=5, null=True, validators=[MinValueValidator(Decimal('0.5')), MaxValueValidator(Decimal('700'))])),
            ('created_at', models.DateTimeField(auto_now_add=True)),
            ('owner', models.ForeignKey(on_delete=django.db.models.deletion.CASCADE, related_name='family_members', to=settings.AUTH_USER_MODEL)),
        ], options={'ordering': ['id']}),
    ]
