from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion

P = django.db.models.deletion.PROTECT


class Migration(migrations.Migration):
    initial = True
    dependencies = [migrations.swappable_dependency(settings.AUTH_USER_MODEL), ('payments','0001_initial')]
    operations = [
        migrations.CreateModel(name='LabTest', fields=[
            ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
            ('code', models.SlugField(unique=True)), ('name', models.CharField(max_length=160)),
            ('category', models.CharField(max_length=40)), ('sample_type', models.CharField(max_length=60)),
            ('description', models.TextField(blank=True)), ('preparation', models.TextField(blank=True)),
            ('report_hours', models.PositiveIntegerField(null=True, blank=True)), ('active', models.BooleanField(default=True)),
        ]),
        migrations.CreateModel(name='DiagnosticCenter', fields=[
            ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
            ('code', models.SlugField(unique=True)), ('name', models.CharField(max_length=160)),
            ('address', models.CharField(max_length=250)), ('license_number', models.CharField(blank=True,max_length=80)),
            ('contact', models.CharField(blank=True,max_length=100)), ('email', models.EmailField(blank=True,max_length=254)),
            ('operating_hours', models.CharField(blank=True,max_length=120)), ('active', models.BooleanField(default=True)),
            ('is_sample', models.BooleanField(default=True)),
        ]),
        migrations.CreateModel(name='LabOffering', fields=[
            ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
            ('fee', models.DecimalField(max_digits=10,decimal_places=2)), ('home_collection', models.BooleanField(default=False)),
            ('home_fee', models.DecimalField(default=0,max_digits=10,decimal_places=2)), ('active', models.BooleanField(default=True)),
            ('test', models.ForeignKey(on_delete=P,related_name='offerings',to='labs.labtest')),
            ('center', models.ForeignKey(on_delete=P,related_name='offerings',to='labs.diagnosticcenter')),
        ], options={'constraints':[models.UniqueConstraint(fields=('test','center'),name='lab_unique_offering'),models.CheckConstraint(condition=models.Q(fee__gte=0,home_fee__gte=0),name='lab_nonnegative_fees')]}),
        migrations.CreateModel(name='LabSlot', fields=[
            ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
            ('starts_at', models.DateTimeField()), ('capacity', models.PositiveIntegerField(default=1)), ('active', models.BooleanField(default=True)),
            ('offering', models.ForeignKey(on_delete=P,related_name='slots',to='labs.laboffering')),
        ], options={'ordering':['starts_at'],'constraints':[models.UniqueConstraint(fields=('offering','starts_at'),name='lab_unique_slot'),models.CheckConstraint(condition=models.Q(capacity__gte=1),name='lab_positive_capacity')]}),
        migrations.CreateModel(name='LabBooking', fields=[
            ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
            ('collection_method', models.CharField(choices=[('center','Visit center'),('home','Home collection')],max_length=10)),
            ('address', models.CharField(blank=True,max_length=300)), ('fee', models.DecimalField(max_digits=12,decimal_places=2)),
            ('status', models.CharField(choices=[('pending','Pending approval'),('confirmed','Confirmed'),('processing','Processing'),('completed','Completed'),('declined','Declined'),('cancelled','Cancelled')],default='pending',max_length=12)),
            ('created_at', models.DateTimeField(auto_now_add=True)),
            ('patient', models.ForeignKey(on_delete=P,related_name='lab_bookings',to=settings.AUTH_USER_MODEL)),
            ('slot', models.ForeignKey(on_delete=P,related_name='bookings',to='labs.labslot')),
        ], options={'ordering':['-created_at'],'constraints':[models.UniqueConstraint(fields=('patient','slot'),condition=models.Q(status__in=['pending','confirmed','processing','completed']),name='lab_unique_active_patient_slot')]}),
        migrations.CreateModel(name='LabReport', fields=[
            ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
            ('filename', models.CharField(max_length=150)), ('pdf', models.BinaryField(editable=False)), ('summary', models.TextField(blank=True)),
            ('uploaded_at', models.DateTimeField(auto_now=True)),
            ('booking', models.OneToOneField(on_delete=P,related_name='report',to='labs.labbooking')),
        ]),
    ]
