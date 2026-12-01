from django.test import SimpleTestCase
from decimal import Decimal
from uuid import uuid4
from .services import parse_selection


class PaymentSelectionTests(SimpleTestCase):
    def setUp(self):
        self.payload = {'checkout_id': str(uuid4()), 'payment_method': 'pay_later', 'expected_amount': '500.00'}

    def test_pay_later(self):
        self.assertEqual(parse_selection(self.payload).expected_amount, Decimal('500.00'))

    def test_wallet(self):
        self.payload.update(payment_method='wallet', wallet_provider='bkash')
        self.assertEqual(parse_selection(self.payload).wallet_provider, 'bkash')

    def test_wallet_requires_provider(self):
        self.payload.update(payment_method='wallet')
        with self.assertRaises(ValueError):
            parse_selection(self.payload)

    def test_invalid_amount(self):
        for value in ('-1', 'NaN', 'Infinity', '2.123', None):
            with self.subTest(value=value), self.assertRaises(ValueError):
                parse_selection({**self.payload, 'expected_amount': value})

    def test_client_cannot_select_paid(self):
        with self.assertRaises(ValueError):
            parse_selection({**self.payload, 'payment_method': 'paid'})
