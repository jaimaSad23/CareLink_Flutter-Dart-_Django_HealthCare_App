from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('payments', '0001_initial')]
    operations = [migrations.AlterField(
        model_name='payment', name='status',
        field=models.CharField(choices=[('unpaid', 'Payment due'), ('test_recorded', 'Payment method recorded — payment due')], max_length=20),
    )]
