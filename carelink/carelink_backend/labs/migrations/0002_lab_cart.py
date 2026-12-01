from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion as deletion


class Migration(migrations.Migration):
    dependencies = [('labs', '0001_initial'), ('payments', '0001_initial'), migrations.swappable_dependency(settings.AUTH_USER_MODEL)]
    operations = [
        migrations.AddField(model_name='labbooking', name='batch_payment', field=models.ForeignKey(blank=True, null=True, on_delete=deletion.PROTECT, related_name='lab_bookings', to='payments.payment')),
        migrations.AddField(model_name='labbooking', name='cart_item_reference', field=models.PositiveBigIntegerField(blank=True, editable=False, null=True)),
        migrations.CreateModel(name='LabCartItem', fields=[
            ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
            ('collection_method', models.CharField(choices=[('center', 'Visit center'), ('home', 'Home collection')], max_length=10)),
            ('address', models.CharField(blank=True, max_length=300)),
            ('created_at', models.DateTimeField(auto_now_add=True)),
            ('patient', models.ForeignKey(on_delete=deletion.CASCADE, related_name='lab_cart_items', to=settings.AUTH_USER_MODEL)),
            ('slot', models.ForeignKey(on_delete=deletion.CASCADE, related_name='cart_items', to='labs.labslot')),
        ], options={'ordering':['id'], 'constraints':[models.UniqueConstraint(fields=('patient','slot'),name='lab_unique_cart_slot')]}),
    ]
