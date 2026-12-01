import uuid
from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):
    initial = True
    dependencies = [migrations.swappable_dependency(settings.AUTH_USER_MODEL)]
    operations = [
        migrations.CreateModel(
            name='Payment',
            fields=[
                ('id', models.UUIDField(default=uuid.uuid4, editable=False, primary_key=True, serialize=False)),
                ('checkout_id', models.UUIDField(editable=False, unique=True)),
                ('source', models.CharField(choices=[('doctor', 'Doctor appointment'), ('medicine', 'Medicine order'), ('lab', 'Lab booking')], max_length=12)),
                ('source_reference', models.CharField(max_length=64)),
                ('amount', models.DecimalField(decimal_places=2, max_digits=12)),
                ('currency', models.CharField(default='BDT', max_length=3)),
                ('method', models.CharField(choices=[('pay_later', 'Pay later'), ('wallet', 'E-Wallet'), ('card', 'Card')], max_length=12)),
                ('wallet_provider', models.CharField(blank=True, default='', max_length=12)),
                ('status', models.CharField(choices=[('unpaid', 'Payment due'), ('test_recorded', 'Test checkout recorded — no funds collected')], max_length=20)),
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('patient', models.ForeignKey(on_delete=django.db.models.deletion.PROTECT, related_name='carelink_payments', to=settings.AUTH_USER_MODEL)),
            ],
            options={
                'ordering': ['-created_at'],
                'constraints': [
                    models.UniqueConstraint(fields=('source', 'source_reference'), name='unique_payment_source_reference'),
                    models.CheckConstraint(condition=models.Q(amount__gte=0), name='payment_amount_nonnegative'),
                ],
            },
        ),
    ]
