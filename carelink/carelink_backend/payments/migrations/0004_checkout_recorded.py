from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('payments', '0003_simulated_payment_status')]
    operations = [migrations.AlterField(
        model_name='payment', name='status',
        field=models.CharField(choices=[
            ('unpaid', 'Payment due'),
            ('test_recorded', 'Payment method recorded — payment due'),
            ('checkout_recorded', 'Checkout completed — no funds collected'),
            ('simulated_success', 'Test payment successful — no real charge'),
        ], max_length=20),
    )]
