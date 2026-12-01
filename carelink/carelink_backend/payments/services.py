"""Shared checkout validation. No payment gateway is connected."""
from dataclasses import dataclass
from decimal import Decimal, InvalidOperation
from uuid import UUID
from .models import Payment


@dataclass(frozen=True)
class PaymentSelection:
    checkout_id: UUID
    method: str
    wallet_provider: str
    expected_amount: Decimal


def parse_selection(data):
    try:
        checkout_id = UUID(str(data.get('checkout_id', '')))
    except (ValueError, TypeError, AttributeError):
        raise ValueError('A valid checkout reference is required.') from None
    method = data.get('payment_method')
    provider = data.get('wallet_provider') or ''
    if method not in ('pay_later', 'wallet', 'card'):
        raise ValueError('Select a valid payment method.')
    if method == 'wallet':
        if provider not in ('bkash', 'nagad', 'rocket'):
            raise ValueError('Select a valid E-Wallet provider.')
    elif provider != '':
        raise ValueError('A wallet provider is only valid for E-Wallet.')
    try:
        raw = data.get('expected_amount')
        if raw is None or len(str(raw)) > 32:
            raise ValueError
        amount = Decimal(str(raw))
        if (not amount.is_finite() or amount < 0 or amount > Decimal('9999999999.99')
                or amount != amount.quantize(Decimal('0.01'))):
            raise ValueError
    except (InvalidOperation, ValueError, TypeError):
        raise ValueError('A valid checkout amount is required.') from None
    return PaymentSelection(checkout_id, method, provider, amount)


def create_payment(*, selection, patient, source, reference, amount):
    # Called inside the source feature's transaction. Never accept a client fee.
    if selection.expected_amount != amount:
        raise ValueError('The fee has changed. Refresh and review the new amount.')
    return Payment.objects.create(
        checkout_id=selection.checkout_id, patient=patient, source=source,
        source_reference=str(reference), amount=amount, method=selection.method,
        wallet_provider=selection.wallet_provider,
        status=Payment.Status.UNPAID if selection.method == Payment.Method.PAY_LATER
        else Payment.Status.TEST_RECORDED,
    )


def payment_receipt(payment):
    return {
        'payment_id': str(payment.pk), 'payment_method': payment.method,
        'wallet_provider': payment.wallet_provider, 'payment_status': payment.status,
        'payment_amount': str(payment.amount), 'payment_currency': payment.currency,
        'payment_amount_collected': '0.00',
    }
