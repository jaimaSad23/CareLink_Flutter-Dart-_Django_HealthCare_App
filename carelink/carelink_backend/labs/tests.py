from datetime import timedelta
from decimal import Decimal
from uuid import uuid4
from django.contrib.auth import get_user_model
from django.test import TestCase, override_settings
from django.utils import timezone
from django.contrib import admin
from django.urls import include, path

urlpatterns = [path('admin/', admin.site.urls), path('api/labs/', include('labs.urls'))]
from rest_framework.test import APIClient
from payments.models import Payment
from .models import DiagnosticCenter, LabTest, LabOffering, LabSlot, LabBooking, LabReport


@override_settings(DEBUG=True, ROOT_URLCONF='labs.urls')
class LabTests(TestCase):
    def setUp(self):
        self.user=get_user_model().objects.create_user(id=1,username='patient')
        self.test=LabTest.objects.create(code='cbc',name='CBC',category='Blood Tests',sample_type='Blood Sample')
        self.center=DiagnosticCenter.objects.create(code='sample',name='Sample Center',address='Dhaka')
        self.offering=LabOffering.objects.create(test=self.test,center=self.center,fee=Decimal('500'),home_collection=True,home_fee=Decimal('50'))
        self.slot=LabSlot.objects.create(offering=self.offering,starts_at=timezone.now()+timedelta(days=1),capacity=1)
        self.client=APIClient()
        self.payload={'slot_id':self.slot.id,'collection_method':'center','address':'','payment_method':'pay_later','wallet_provider':'','expected_amount':'500.00','checkout_id':str(uuid4())}

    def test_checkout_and_replay(self):
        first=self.client.post('/bookings/',self.payload,format='json')
        self.assertEqual(first.status_code,201)
        self.assertEqual(first.data['status'],'pending')
        self.assertEqual(first.data['payment_status'],'unpaid')
        self.assertEqual(self.client.post('/bookings/',self.payload,format='json').status_code,200)
        self.assertEqual(LabBooking.objects.count(),1)
        self.assertEqual(Payment.objects.filter(source='lab').count(),1)
        self.assertEqual(self.client.get(f'/offerings/{self.offering.pk}/slots/').data,[])
        second=dict(self.payload,checkout_id=str(uuid4()))
        self.assertEqual(self.client.post('/bookings/',second,format='json').status_code,409)

    def test_fee_and_home_validation(self):
        self.assertEqual(self.client.post('/bookings/',dict(self.payload,expected_amount='1.00'),format='json').status_code,409)
        self.assertEqual(self.client.post('/bookings/',dict(self.payload,collection_method='home'),format='json').status_code,400)
        self.assertEqual(LabBooking.objects.count(),0)
        self.assertEqual(Payment.objects.count(),0)

    def test_report_and_privacy(self):
        r=self.client.post('/bookings/',self.payload,format='json'); booking=LabBooking.objects.get(pk=r.data['id'])
        self.assertEqual(self.client.get(f'/bookings/{booking.pk}/report/').status_code,404)
        booking.status='completed'; booking.save(update_fields=['status'])
        LabReport.objects.create(booking=booking,filename='sample.pdf',pdf=b'%PDF-1.4\n',summary='Sample report')
        self.assertTrue(self.client.get('/bookings/').data[0]['has_report'])
        self.assertEqual(self.client.get(f'/bookings/{booking.pk}/report/').data['summary'],'Sample report')
        self.assertEqual(self.client.get(f'/bookings/{booking.pk}/report/download/').status_code,200)
        with self.settings(DEBUG=False):
            self.assertEqual(self.client.get('/bookings/').status_code,403)

    @override_settings(ROOT_URLCONF='labs.tests')
    def test_admin_report_workflow(self):
        from django.core.files.uploadedfile import SimpleUploadedFile
        from django.test import RequestFactory
        r=self.client.post('/api/labs/bookings/',self.payload,format='json')
        self.assertEqual(r.status_code,201)
        b=LabBooking.objects.get(pk=r.data['id'])
        request=RequestFactory().post('/admin/labs/labbooking/')
        request.user=get_user_model().objects.create_superuser(username='staff',password='test-only')
        self.client.force_login(request.user)
        # Admin actions are tested through the real authenticated admin endpoint.
        for action,target in [('approve','confirmed'),('collect','processing')]:
            response=self.client.post('/admin/labs/labbooking/',{'action':action,'_selected_action':b.pk,'index':0})
            self.assertEqual(response.status_code,302)
            b.refresh_from_db();self.assertEqual(b.status,target)
        response=self.client.post('/admin/labs/labreport/add/',{'booking':b.pk,'summary':'Sample report','upload':SimpleUploadedFile('sample.pdf',b'%PDF-1.4\n',content_type='application/pdf'),'_save':'Save'})
        self.assertEqual(response.status_code,302)
        b.refresh_from_db();self.assertEqual(b.status,'completed')
        self.assertTrue(LabReport.objects.filter(booking=b).exists())

    def test_seed_catalogue_and_repeat(self):
        from django.core.management import call_command
        from io import StringIO
        call_command('seed_labs', stdout=StringIO())
        self.assertEqual(LabTest.objects.count(),8)
        self.assertEqual(DiagnosticCenter.objects.filter(is_sample=True).count(),7)
        count=LabSlot.objects.count()
        self.assertGreater(count,2000)
        call_command('seed_labs', stdout=StringIO())
        self.assertEqual(LabSlot.objects.count(),count)
