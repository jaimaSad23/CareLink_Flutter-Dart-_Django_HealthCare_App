from django.conf import settings
from django.db import models
from django.db.models import Q


class MedicineCartItem(models.Model):
    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    medicine = models.ForeignKey('medicines.Medicine', on_delete=models.CASCADE)
    quantity = models.PositiveIntegerField(default=1)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=['patient', 'medicine'], name='unique_patient_medicine_cart'),
            models.CheckConstraint(condition=Q(quantity__gte=1, quantity__lte=10), name='medicine_cart_quantity_range'),
        ]


class MedicineOrder(models.Model):
    class Status(models.TextChoices):
        PLACED = 'placed', 'Order placed'
        PROCESSING = 'processing', 'Processing'
        DISPATCHED = 'dispatched', 'Out for delivery'
        DELIVERED = 'delivered', 'Delivered'
        CANCELLED = 'cancelled', 'Cancelled'

    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT)
    payment = models.OneToOneField('payments.Payment', on_delete=models.PROTECT)
    items = models.JSONField()
    delivery_address = models.CharField(max_length=500)
    customer_note = models.CharField(max_length=500, blank=True)
    promo_code = models.CharField(max_length=20, blank=True)
    subtotal = models.DecimalField(max_digits=12, decimal_places=2)
    delivery_fee = models.DecimalField(max_digits=12, decimal_places=2)
    discount = models.DecimalField(max_digits=12, decimal_places=2)
    total = models.DecimalField(max_digits=12, decimal_places=2)
    status = models.CharField(max_length=12, choices=Status.choices, default=Status.PLACED)
    created_at = models.DateTimeField(auto_now_add=True)
