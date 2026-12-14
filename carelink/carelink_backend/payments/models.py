import uuid
from django.conf import settings
from django.db import models


class Payment(models.Model):
    class Source(models.TextChoices):
        DOCTOR = 'doctor', 'Doctor appointment'
        MEDICINE = 'medicine', 'Medicine order'
        LAB = 'lab', 'Lab booking'

    class Method(models.TextChoices):
        PAY_LATER = 'pay_later', 'Pay later'
        WALLET = 'wallet', 'E-Wallet'
        CARD = 'card', 'Card'

    class Status(models.TextChoices):
        UNPAID = 'unpaid', 'Payment due'
        TEST_RECORDED = 'test_recorded', 'Payment method recorded — payment due'
        CHECKOUT_RECORDED = 'checkout_recorded', 'Checkout completed — no funds collected'
        SIMULATED = 'simulated_success', 'Test payment successful — no real charge'

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    checkout_id = models.UUIDField(unique=True, editable=False)
    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT,
                                related_name='carelink_payments')
    source = models.CharField(max_length=12, choices=Source.choices)
    # Reference is assigned by the server after creating the corresponding record.
    # Separate feature tables have different IDs and migration histories.
    source_reference = models.CharField(max_length=64)
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    currency = models.CharField(max_length=3, default='BDT')
    method = models.CharField(max_length=12, choices=Method.choices)
    wallet_provider = models.CharField(max_length=12, blank=True, default='')
    status = models.CharField(max_length=20, choices=Status.choices)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=['source', 'source_reference'],
                                    name='unique_payment_source_reference'),
            models.CheckConstraint(condition=models.Q(amount__gte=0),
                                   name='payment_amount_nonnegative'),
        ]
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.source} {self.source_reference} — {self.amount} {self.currency}'
