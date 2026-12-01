from django.conf import settings
from django.db import models


class LabTest(models.Model):
    code = models.SlugField(unique=True)
    name = models.CharField(max_length=160)
    category = models.CharField(max_length=40)
    sample_type = models.CharField(max_length=60)
    description = models.TextField(blank=True)
    preparation = models.TextField(blank=True)
    report_hours = models.PositiveIntegerField(null=True, blank=True)
    active = models.BooleanField(default=True)

    def __str__(self):
        return self.name


class DiagnosticCenter(models.Model):
    code = models.SlugField(unique=True)
    name = models.CharField(max_length=160)
    address = models.CharField(max_length=250)
    license_number = models.CharField(max_length=80, blank=True)
    contact = models.CharField(max_length=100, blank=True)
    email = models.EmailField(blank=True)
    operating_hours = models.CharField(max_length=120, blank=True)
    active = models.BooleanField(default=True)
    is_sample = models.BooleanField(default=True)

    def __str__(self):
        return self.name


class LabOffering(models.Model):
    test = models.ForeignKey(LabTest, on_delete=models.PROTECT, related_name='offerings')
    center = models.ForeignKey(DiagnosticCenter, on_delete=models.PROTECT, related_name='offerings')
    fee = models.DecimalField(max_digits=10, decimal_places=2)
    home_collection = models.BooleanField(default=False)
    home_fee = models.DecimalField(max_digits=10, decimal_places=2, default=0)
    active = models.BooleanField(default=True)

    class Meta:
        constraints = [models.UniqueConstraint(fields=['test','center'], name='lab_unique_offering'),
                       models.CheckConstraint(condition=models.Q(fee__gte=0, home_fee__gte=0), name='lab_nonnegative_fees')]

    def __str__(self):
        return f'{self.test} — {self.center}'


class LabWeeklySlot(models.Model):
    class Weekday(models.IntegerChoices):
        MONDAY = 1, 'Monday'
        TUESDAY = 2, 'Tuesday'
        WEDNESDAY = 3, 'Wednesday'
        THURSDAY = 4, 'Thursday'
        FRIDAY = 5, 'Friday'
        SATURDAY = 6, 'Saturday'
        SUNDAY = 7, 'Sunday'

    offering = models.ForeignKey(LabOffering, on_delete=models.PROTECT, related_name='weekly_slots')
    day_of_week = models.PositiveSmallIntegerField(choices=Weekday.choices)
    start_time = models.TimeField(help_text='Bangladesh local time (UTC+06:00).')
    capacity = models.PositiveIntegerField(default=1)
    active = models.BooleanField(default=True)

    class Meta:
        ordering = ['day_of_week', 'start_time']
        constraints = [
            models.UniqueConstraint(fields=['offering', 'day_of_week', 'start_time'], name='lab_unique_weekly_slot'),
            models.CheckConstraint(condition=models.Q(day_of_week__gte=1, day_of_week__lte=7), name='lab_valid_weekday'),
            models.CheckConstraint(condition=models.Q(capacity__gte=1), name='lab_weekly_positive_capacity'),
        ]

    def __str__(self):
        return f'{self.offering} — {self.get_day_of_week_display()} {self.start_time:%H:%M}'


class LabSlot(models.Model):
    """A concrete dated occurrence; retained for carts, bookings and reports."""
    offering = models.ForeignKey(LabOffering, on_delete=models.PROTECT, related_name='slots')
    starts_at = models.DateTimeField()
    capacity = models.PositiveIntegerField(default=1)
    active = models.BooleanField(default=True)

    class Meta:
        ordering = ['starts_at']
        constraints = [models.UniqueConstraint(fields=['offering','starts_at'], name='lab_unique_slot'),
                       models.CheckConstraint(condition=models.Q(capacity__gte=1), name='lab_positive_capacity')]

    def __str__(self):
        return f'{self.offering} — {self.starts_at}'


class LabBooking(models.Model):
    class Status(models.TextChoices):
        PENDING = 'pending', 'Pending approval'
        CONFIRMED = 'confirmed', 'Confirmed'
        PROCESSING = 'processing', 'Processing'
        COMPLETED = 'completed', 'Completed'
        DECLINED = 'declined', 'Declined'
        CANCELLED = 'cancelled', 'Cancelled'

    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name='lab_bookings')
    slot = models.ForeignKey(LabSlot, on_delete=models.PROTECT, related_name='bookings')
    collection_method = models.CharField(max_length=10, choices=[('center','Visit center'),('home','Home collection')])
    address = models.CharField(max_length=300, blank=True)
    fee = models.DecimalField(max_digits=12, decimal_places=2)
    status = models.CharField(max_length=12, choices=Status.choices, default=Status.PENDING)
    created_at = models.DateTimeField(auto_now_add=True)
    batch_payment = models.ForeignKey('payments.Payment', null=True, blank=True, on_delete=models.PROTECT, related_name='lab_bookings')
    cart_item_reference = models.PositiveBigIntegerField(null=True, blank=True, editable=False)

    class Meta:
        ordering = ['-created_at']
        constraints = [models.UniqueConstraint(fields=['patient','slot'], condition=models.Q(status__in=['pending','confirmed','processing','completed']), name='lab_unique_active_patient_slot')]

    def __str__(self):
        return f'Lab booking #{self.pk} — {self.slot.offering.test}'


class LabReport(models.Model):
    booking = models.OneToOneField(LabBooking, on_delete=models.PROTECT, related_name='report')
    filename = models.CharField(max_length=150)
    pdf = models.BinaryField(editable=False)
    summary = models.TextField(blank=True)
    uploaded_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f'Report for booking #{self.booking_id}'


class LabCartItem(models.Model):
    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='lab_cart_items')
    slot = models.ForeignKey(LabSlot, on_delete=models.CASCADE, related_name='cart_items')
    collection_method = models.CharField(max_length=10, choices=[('center', 'Visit center'), ('home', 'Home collection')])
    address = models.CharField(max_length=300, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['id']
        constraints = [models.UniqueConstraint(fields=['patient', 'slot'], name='lab_unique_cart_slot')]

    def __str__(self):
        return f'Lab cart item #{self.pk}'


class PatientNotificationRead(models.Model):
    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    event_key = models.CharField(max_length=120)
    read_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [models.UniqueConstraint(fields=['patient', 'event_key'], name='unique_patient_notification_read')]
