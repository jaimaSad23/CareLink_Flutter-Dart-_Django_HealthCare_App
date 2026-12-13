from django.db import IntegrityError, transaction
from django.db.models import Count, Exists, Min, OuterRef, Q
from django.http import FileResponse
from django.utils import timezone
from rest_framework import permissions
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework.exceptions import NotFound, ValidationError
from io import BytesIO
from patients.authentication import PatientAuthentication, ReportTicketAuthentication, digest
from patients.models import ReportDownloadTicket
from datetime import timedelta
import secrets
from payments.models import Payment
from payments.services import parse_selection, create_payment
from .models import DiagnosticCenter, LabTest, LabOffering, LabSlot, LabWeeklySlot, LabBooking, LabReport
from .serializers import ACTIVE, center_data, test_data, offering_data, slot_data, booking_data
from config.fast_cache import cached_catalogue
from .scheduling import next_occurrence, weekly_for_occurrence, effective_capacity


class PatientView(APIView):
    authentication_classes = [PatientAuthentication]
    permission_classes = [permissions.IsAuthenticated]

    def finalize_response(self, request, response, *args, **kwargs):
        result = super().finalize_response(request, response, *args, **kwargs)
        result['Cache-Control'] = 'private, no-store'
        return result


def offerings():
    return LabOffering.objects.filter(active=True, test__active=True, center__active=True).select_related('test','center')


def bookings(patient):
    return LabBooking.objects.filter(patient=patient).select_related('slot__offering__test','slot__offering__center','batch_payment').annotate(_report_count=Exists(LabReport.objects.filter(booking_id=OuterRef('pk'))))


class CatalogueView(PatientView):
    def get(self, request):
        return Response(cached_catalogue(request, self.build))

    def build(self):
        tests = LabTest.objects.filter(active=True).annotate(min_fee=Min('offerings__fee',filter=Q(offerings__active=True,offerings__center__active=True))).filter(min_fee__isnull=False).order_by('id')
        return {'tests':[test_data(t) for t in tests],
                'centers':[center_data(c) for c in DiagnosticCenter.objects.filter(active=True).order_by('name')]}


class OfferingsView(PatientView):
    def get(self, request, test_id):
        return Response(cached_catalogue(request, lambda: [offering_data(o) for o in offerings().filter(
            test_id=test_id).order_by('fee', 'center__name')]))


class SlotsView(PatientView):
    def get(self, request, offering_id):
        if not offerings().filter(pk=offering_id).exists():
            raise NotFound('Test offering unavailable.')
        now = timezone.now()
        weekly = list(LabWeeklySlot.objects.filter(offering_id=offering_id, active=True))
        candidates = [(w, next_occurrence(w.day_of_week, w.start_time, now)) for w in weekly]
        existing = {s.starts_at: s for s in LabSlot.objects.filter(
            offering_id=offering_id, starts_at__in=[date for _, date in candidates],
        ).annotate(
            used=Count('bookings', filter=Q(bookings__status__in=ACTIVE)),
            mine=Count('bookings', filter=Q(bookings__status__in=ACTIVE, bookings__patient=request.user)),
        )}
        result = []
        for w, date in candidates:
            occurrence = existing.get(date)
            if occurrence and (not occurrence.active or occurrence.mine or
                               occurrence.used >= effective_capacity(occurrence, w)):
                continue
            row = slot_data(w, date)
            if getattr(request, 'query_params', {}).get('weekly_only') == '1':
                row.pop('starts_at', None)
            result.append(row)
        return Response(result)


class BookingView(PatientView):
    def get(self, request):
        rows = list(bookings(request.user))
        from portal.services import latest_replies
        replies = latest_replies('lab', [b.pk for b in rows])  # one query, not two per booking
        for b in rows:
            b.portal_reply = replies[b.pk]
        payments = {p.source_reference:p for p in Payment.objects.filter(patient=request.user,source=Payment.Source.LAB,source_reference__in=[str(b.pk) for b in rows])}
        return Response([booking_data(b, b.batch_payment or payments.get(str(b.pk))) for b in rows])

    def post(self, request):
        try:
            selection = parse_selection(request.data)
            slot_id = int(request.data.get('slot_id',''))
            if slot_id <= 0:
                raise ValueError('Select a valid slot.')
        except (ValueError,TypeError) as e:
            raise ValidationError(str(e)) from None
        method = request.data.get('collection_method')
        address = request.data.get('address','')
        if method not in ('center','home') or not isinstance(address,str) or len(address.strip())>300:
            raise ValidationError('Invalid collection details.')
        address = address.strip() if method=='home' else ''
        if method=='home' and not address:
            raise ValidationError('A collection address is required.')
        try:
            with transaction.atomic():
                # Serialize same-patient retries, then lock the slot for capacity checks.
                patient = type(request.user).objects.select_for_update().get(pk=request.user.pk)
                previous = Payment.objects.filter(checkout_id=selection.checkout_id).first()
                if previous:
                    if previous.patient_id!=patient.pk or previous.source!=Payment.Source.LAB:
                        return Response({'detail':'Checkout reference is already in use.'},status=409)
                    if not previous.source_reference.isdigit():
                        return Response({'detail':'Checkout reference belongs to a cart checkout.'},status=409)
                    b = bookings(patient).filter(pk=previous.source_reference).first()
                    if not b or b.slot_id!=slot_id or b.collection_method!=method or b.address!=address or previous.amount!=selection.expected_amount or previous.method!=selection.method or previous.wallet_provider!=selection.wallet_provider:
                        return Response({'detail':'Checkout reference belongs to a different request.'},status=409)
                    return Response(booking_data(b,previous))
                slot = LabSlot.objects.select_for_update().filter(pk=slot_id).first()
                if not slot or not slot.active or slot.starts_at<=timezone.now():
                    return Response({'detail':'This slot is no longer available.'},status=409)
                o = offerings().filter(pk=slot.offering_id).first()
                if not o:
                    return Response({'detail':'This offering is no longer available.'},status=409)
                if method=='home' and not o.home_collection:
                    raise ValidationError('Home collection is not offered for this test.')
                weekly = weekly_for_occurrence(slot)
                if weekly is None:
                    return Response({'detail':'This weekly time is no longer available.'},status=409)
                active = slot.bookings.filter(status__in=ACTIVE)
                if active.filter(patient=patient).exists() or active.count()>=effective_capacity(slot, weekly):
                    return Response({'detail':'Slot is full or already booked by you.'},status=409)
                amount = o.fee + (o.home_fee if method=='home' else 0)
                if amount!=selection.expected_amount:
                    return Response({'detail':'The fee has changed. Refresh and review the new amount.'},status=409)
                b = LabBooking.objects.create(patient=patient,slot=slot,collection_method=method,address=address,fee=amount)
                payment = create_payment(selection=selection,patient=patient,source=Payment.Source.LAB,reference=b.pk,amount=amount)
                return Response(booking_data(b,payment),status=201)
        except IntegrityError:
            return Response({'detail':'Checkout conflict. Refresh your bookings before retrying.'},status=409)
        except ValueError as e:
            raise ValidationError(str(e)) from None


class ReportView(PatientView):
    def get(self, request, booking_id):
        report = LabReport.objects.filter(booking_id=booking_id,booking__patient=request.user,booking__status='completed').defer('pdf').first()
        if report is None:
            raise NotFound('Report is not available yet.')
        return Response({'filename':report.filename,'summary':report.summary,'uploaded_at':report.uploaded_at.isoformat()})


class ReportDownloadTicketView(PatientView):
    def post(self, request, booking_id):
        if not LabReport.objects.filter(booking_id=booking_id, booking__patient=request.user, booking__status='completed').exists():
            raise NotFound('Report is not available yet.')
        value = secrets.token_urlsafe(32)
        ReportDownloadTicket.objects.filter(expires_at__lte=timezone.now()).delete()
        ReportDownloadTicket.objects.create(token_digest=digest(value), session=request.auth,
            booking_id=booking_id, expires_at=timezone.now() + timedelta(seconds=60))
        return Response({'ticket': value})


class ReportDownloadView(PatientView):
    authentication_classes = [PatientAuthentication, ReportTicketAuthentication]
    def get(self, request, booking_id):
        report = LabReport.objects.filter(booking_id=booking_id,booking__patient=request.user,booking__status='completed').first()
        if report is None:
            raise NotFound('Report is not available yet.')
        response = FileResponse(BytesIO(bytes(report.pdf)),as_attachment=True,filename=report.filename,content_type='application/pdf')
        response['Cache-Control']='private, no-store'
        response['X-Content-Type-Options']='nosniff'
        response['Referrer-Policy']='no-referrer'
        return response
