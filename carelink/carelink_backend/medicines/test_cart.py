from decimal import Decimal
from uuid import uuid4

from django.contrib.auth import get_user_model
from django.test import override_settings
from rest_framework.test import APITestCase

from payments.models import Payment
from .models import Category, Medicine, MedicineCartItem, MedicineOrder


@override_settings(DEBUG=True)
class MedicineCartTests(APITestCase):
    base = '/api/medicines/cart/'

    def setUp(self):
        self.patient = get_user_model().objects.create_user(id=1, username='demo-patient')
        self.other = get_user_model().objects.create_user(id=2, username='other-patient')
        category = Category.objects.create(name='Test category')
        self.medicine = Medicine.objects.create(name='Sample OTC product', generic_name='Sample',
            price=Decimal('95.50'), category=category, dosage_form='Sample pack', manufacturer='Demo')

    def add(self, quantity=1):
        return self.client.post(self.base, {'medicine_id': self.medicine.pk, 'quantity': quantity}, format='json')

    def checkout_data(self, *, promo='', amount='145.50'):
        items = self.client.get(self.base).json()
        return {'items': [{k: item[k] for k in ('id', 'quantity', 'unit_price')} for item in items],
            'delivery_address': 'Demo address', 'customer_note': '', 'promo_code': promo,
            'checkout_id': str(uuid4()), 'payment_method': 'pay_later', 'wallet_provider': '',
            'expected_amount': amount}

    def checkout(self, data):
        return self.client.post(self.base + 'checkout/', data, format='json')

    def test_empty_add_merge_update_remove(self):
        self.assertEqual(self.client.get(self.base).json(), [])
        self.assertEqual(self.add(2).status_code, 200)
        rows = self.add(3).json()
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]['quantity'], 5)
        url = f"{self.base}{rows[0]['id']}/"
        self.assertEqual(self.client.patch(url, {'quantity': 2}, format='json').json()[0]['quantity'], 2)
        self.assertEqual(self.client.delete(url).json(), [])

    def test_quantity_limits(self):
        self.assertEqual(self.add(10).status_code, 200)
        self.assertEqual(self.add().status_code, 400)
        self.assertEqual(self.add(0).status_code, 400)
        self.assertEqual(MedicineCartItem.objects.get().quantity, 10)

    def test_patient_isolation(self):
        foreign = MedicineCartItem.objects.create(patient=self.other, medicine=self.medicine, quantity=1)
        self.assertEqual(self.client.get(self.base).json(), [])
        url = f'{self.base}{foreign.pk}/'
        self.assertEqual(self.client.patch(url, {'quantity': 2}, format='json').status_code, 404)
        self.assertEqual(self.client.delete(url).status_code, 404)
        self.assertTrue(MedicineCartItem.objects.filter(pk=foreign.pk).exists())

    def test_checkout_and_idempotency(self):
        self.add()
        data = self.checkout_data()
        first = self.checkout(data)
        self.assertEqual(first.status_code, 201, first.data)
        self.assertEqual(Decimal(first.data['total']), Decimal('145.50'))
        self.assertEqual(first.data['payment_amount_collected'], '0.00')
        self.assertEqual(first.data['cart_count'], 0)
        self.assertFalse(MedicineCartItem.objects.exists())
        again = self.checkout(data)
        self.assertEqual(again.status_code, 200)
        self.assertEqual(again.data['order_id'], first.data['order_id'])
        self.assertEqual(MedicineOrder.objects.count(), 1)
        self.assertEqual(Payment.objects.count(), 1)
        data['delivery_address'] = 'Different address'
        self.assertEqual(self.checkout(data).status_code, 409)

    def test_wrong_amount_or_price_change_does_not_clear_cart(self):
        self.add()
        self.assertEqual(self.checkout(self.checkout_data(amount='0.00')).status_code, 409)
        data = self.checkout_data()
        self.medicine.price = Decimal('96.00')
        self.medicine.save(update_fields=['price'])
        self.assertEqual(self.checkout(data).status_code, 409)
        self.assertTrue(MedicineCartItem.objects.exists())
        self.assertFalse(Payment.objects.exists())
        self.assertFalse(MedicineOrder.objects.exists())

    def test_demo_promo_and_free_delivery(self):
        self.add(6)  # 573 taka, no delivery fee, 57 taka promo discount.
        data = self.checkout_data(promo='CARELINK10', amount='516.00')
        data['payment_method'] = 'wallet'
        data['wallet_provider'] = 'bkash'
        response = self.checkout(data)
        self.assertEqual(response.status_code, 201, response.data)
        self.assertEqual(Decimal(response.data['delivery_fee']), 0)
        self.assertEqual(Decimal(response.data['discount']), 57)
        self.assertEqual(response.data['payment_status'], 'test_recorded')

    def test_unavailable_and_prescription_items_cannot_checkout(self):
        self.add()
        data = self.checkout_data()
        self.medicine.in_stock = False
        self.medicine.save(update_fields=['in_stock'])
        self.assertEqual(self.checkout(data).status_code, 409)
        self.assertEqual(self.add().status_code, 409)
        self.medicine.in_stock = True
        self.medicine.requires_prescription = True
        self.medicine.save(update_fields=['in_stock', 'requires_prescription'])
        self.assertEqual(self.checkout(data).status_code, 400)
        self.assertFalse(MedicineOrder.objects.exists())
        self.assertTrue(MedicineCartItem.objects.exists())

    @override_settings(DEBUG=False)
    def test_disabled_in_production(self):
        self.assertEqual(self.client.get(self.base).status_code, 403)
