from datetime import timedelta
from decimal import Decimal
from uuid import uuid4
from django.contrib.auth import get_user_model
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APIClient
from payments.models import Payment
from .models import LabTest, DiagnosticCenter, LabOffering, LabSlot, LabCartItem, LabBooking


@override_settings(DEBUG=True, ROOT_URLCONF='labs.urls')
class CartTests(TestCase):
    def setUp(self):
        self.patient = get_user_model().objects.create_user(id=1, username='patient')
        self.center = DiagnosticCenter.objects.create(code='sample', name='Sample Center', address='Dhaka')
        self.slots = []
        for index, fee in enumerate(['500.00', '900.00']):
            test = LabTest.objects.create(code=f'test-{index}', name=f'Test {index}', category='Blood Tests', sample_type='Blood')
            offering = LabOffering.objects.create(test=test, center=self.center, fee=Decimal(fee), home_collection=True, home_fee=Decimal('50'))
            self.slots.append(LabSlot.objects.create(offering=offering, starts_at=timezone.now()+timedelta(days=1), capacity=1))
        self.client = APIClient()

    def add(self, slot, method='center', address=''):
        return self.client.post('/cart/', {'slot_id':slot.pk,'collection_method':method,'address':address}, format='json')

    def prepare(self):
        self.assertEqual(self.add(self.slots[0]).status_code,201)
        self.assertEqual(self.add(self.slots[1], 'home', 'Sample address').status_code,201)
        rows=self.client.get('/cart/').data
        return {'item_ids':[i['id'] for i in rows],'checkout_id':str(uuid4()),'payment_method':'wallet','wallet_provider':'bkash','expected_amount':'1450.00'}

    def test_multiple_checkout_one_payment_and_retry(self):
        p=self.prepare()
        self.assertEqual(LabBooking.objects.count(),0)
        response=self.client.post('/cart/checkout/',p,format='json')
        self.assertEqual(response.status_code,201, response.data)
        self.assertEqual(len(response.data['bookings']),2)
        self.assertEqual(response.data['payment_amount_collected'],'0.00')
        self.assertEqual(Payment.objects.count(),1)
        payment=Payment.objects.get()
        self.assertEqual(payment.amount,Decimal('1450.00'))
        self.assertEqual(LabBooking.objects.filter(batch_payment=payment).count(),2)
        self.assertEqual(LabCartItem.objects.count(),0)
        replay=self.client.post('/cart/checkout/',p,format='json')
        self.assertEqual(replay.status_code,200)
        self.assertEqual(replay.data['payment_id'],response.data['payment_id'])
        self.assertEqual(LabBooking.objects.count(),2)
        self.assertEqual(Payment.objects.count(),1)
        self.assertEqual({b['payment_id'] for b in self.client.get('/bookings/').data},{str(payment.pk)})

    def test_price_change_rolls_back_entire_checkout(self):
        p=self.prepare()
        LabOffering.objects.filter(pk=self.slots[0].offering_id).update(fee=Decimal('600'))
        self.assertEqual(self.client.post('/cart/checkout/',p,format='json').status_code,409)
        self.assertEqual(LabCartItem.objects.count(),2)
        self.assertEqual(LabBooking.objects.count(),0)
        self.assertEqual(Payment.objects.count(),0)

    def test_unavailable_slot_rolls_back_all(self):
        p=self.prepare()
        LabSlot.objects.filter(pk=self.slots[1].pk).update(active=False)
        self.assertEqual(self.client.post('/cart/checkout/',p,format='json').status_code,409)
        self.assertEqual(LabCartItem.objects.count(),2)
        self.assertEqual(LabBooking.objects.count(),0)
        self.assertEqual(Payment.objects.count(),0)

    def test_duplicate_update_remove_and_isolation(self):
        self.assertEqual(self.add(self.slots[0]).status_code,201)
        self.assertEqual(self.add(self.slots[0]).status_code,200)
        self.assertEqual(LabCartItem.objects.count(),1)
        other=get_user_model().objects.create_user(username='other')
        foreign=LabCartItem.objects.create(patient=other,slot=self.slots[1],collection_method='center')
        self.assertEqual(len(self.client.get('/cart/').data),1)
        self.client.delete(f'/cart/{foreign.pk}/')
        self.assertTrue(LabCartItem.objects.filter(pk=foreign.pk).exists())
        item=LabCartItem.objects.get(patient=self.patient)
        self.assertEqual(self.client.delete(f'/cart/{item.pk}/').data,[])
        with self.settings(DEBUG=False):
            self.assertEqual(self.client.get('/cart/').status_code,403)

    def test_missing_or_foreign_item_no_payment(self):
        p=self.prepare()
        p['item_ids'].append(9999)
        self.assertEqual(self.client.post('/cart/checkout/',p,format='json').status_code,409)
        self.assertEqual(Payment.objects.count(),0)
        self.assertEqual(LabBooking.objects.count(),0)
