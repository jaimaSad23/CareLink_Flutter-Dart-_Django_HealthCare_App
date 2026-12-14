from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('payments', '0002_payment_status_label')]
    operations = [migrations.AlterField(
        model_name='payment', name='status',
        field=models.CharField(choices=[('unpaid', 'Payment due'), ('test_recorded', 'Payment method recorded — payment due'), ('simulated_success', 'Test payment successful — no real charge')], max_length=20),
    )]
