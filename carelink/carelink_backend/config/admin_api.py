"""Administrator dashboard API for the CareLink Flutter app.

Every endpoint requires an administrator session (AdminAuthentication) and the matching
Django model permission (view_* to read, change_* to update). Superusers have them all.
Status changes are reflected in the patient's notifications automatically.
"""
from datetime import time, timedelta
from decimal import Decimal
from pathlib import PurePath

from django.contrib.auth import get_user_model
from django.core.exceptions import ValidationError as DjangoValidationError
from django.core.validators import URLValidator
from django.db import transaction
from django.db.models import Count, Q, Sum
from django.db.models.functions import TruncDate
from django.utils import timezone
from rest_framework.exceptions import NotFound, ValidationError
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.permissions import BasePermission, IsAuthenticated
from rest_framework.response import Response

from ai_assistant.models import ChatMessage, ChatSession
from doctors.models import Appointment, Doctor, DoctorSlot
from labs.models import DiagnosticCenter, LabBooking, LabReport, LabTest
from medicines.cart_models import MedicineOrder
from medicines.models import Medicine
from medication.models import Prescription
from patients.auth_views import PrivateView
from patients.authentication import AdminAuthentication
from payments.models import Payment
from portal.models import RequestUpdate
from portal.services import record, updates_for

User = get_user_model()

APPOINTMENT_FLOW = {
    'pending': {'confirmed', 'declined', 'cancelled'},
    'confirmed': {'completed', 'cancelled'},
}
LAB_FLOW = {
    'pending': {'confirmed', 'declined', 'cancelled'},
    'confirmed': {'processing', 'cancelled'},
    'processing': {'completed'},
}
ORDER_FLOW = {
    'placed': {'processing', 'cancelled'},
    'processing': {'dispatched', 'cancelled'},
    'dispatched': {'delivered'},
}


def can(user, model, action='view'):
    meta = model._meta
    return user.has_perm(f'{meta.app_label}.{action}_{meta.model_name}') or (
        action == 'view' and user.has_perm(f'{meta.app_label}.change_{meta.model_name}'))


class ModelPermission(BasePermission):
    message = 'Your administrator account does not have permission for this section.'

    def has_permission(self, request, view):
        action = 'view' if request.method in ('GET', 'HEAD', 'OPTIONS') else 'change'
        return can(request.user, view.model, action)


class AdminView(PrivateView):
    authentication_classes = [AdminAuthentication]
    permission_classes = [IsAuthenticated, ModelPermission]
    model = None


def person(user):
    if user is None:
        return ''
    return user.get_full_name().strip() or user.get_username()


def money(value):
    return str((value or Decimal('0')).quantize(Decimal('0.01')))


def limit_from(request, default=50):
    try:
        return max(1, min(200, int(request.query_params.get('limit', default))))
    except (TypeError, ValueError):
        return default


def status_counts(queryset, choices):
    counts = dict(queryset.values_list('status').annotate(n=Count('pk')).values_list('status', 'n'))
    return {value: counts.get(value, 0) for value, _ in choices}


WEEKDAYS = ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday')
DHAKA_OFFSET = timedelta(hours=6)


def local_day(moment):
    return WEEKDAYS[(moment + DHAKA_OFFSET).weekday()] if moment else None


def local_time(moment):
    return (moment + DHAKA_OFFSET).strftime('%H:%M:%S') if moment else None


def read_reply(request):
    """Optional text (and video link) that is sent back to the patient app."""
    message = request.data.get('message', '') or ''
    link = request.data.get('meeting_link', '') or ''
    if not isinstance(message, str) or len(message.strip()) > 1000:
        raise ValidationError({'message': 'Write at most 1000 characters.'})
    if not isinstance(link, str) or len(link.strip()) > 500:
        raise ValidationError({'meeting_link': 'Enter a valid link.'})
    link = link.strip()
    if link:
        try:
            URLValidator(schemes=['https', 'http'])(link)
        except DjangoValidationError:
            raise ValidationError({'meeting_link': 'Enter a valid https:// link.'}) from None
    return message.strip(), link


def apply_change(request, row, flow, kind, noun):
    """Change status and/or send a reply. Every change is stored and shown to the patient."""
    new = request.data.get('status') or None
    message, link = read_reply(request)
    if new is None and not (message or link):
        raise ValidationError({'detail': 'Choose a new status or write a message for the patient.'})
    if new is not None:
        if new not in flow.get(row.status, ()):
            raise ValidationError({'status': f'{noun} that is {row.get_status_display().lower()} cannot become “{new}”.'})
        row.status = new
        row.save(update_fields=['status'])
    record(patient=row.patient, kind=kind, reference=row.pk, status=new or '',
           message=message, meeting_link=link, admin=request.user)


# ------------------------------------------------------------------ serializers

def appointment_row(a):
    card = a.patient_card or {}
    doctor = a.doctor or a.slot.doctor
    payment = Payment.objects.filter(source=Payment.Source.DOCTOR, source_reference=str(a.pk)).first()
    return {
        'id': a.pk, 'patient': person(a.patient), 'patient_username': a.patient.get_username(),
        'doctor': doctor.full_name, 'doctor_id': doctor.pk, 'specialty': doctor.specialty,
        'hospital': doctor.hospital, 'date': card.get('appointment_date'),
        'day': card.get('day_of_week') or a.slot.day_of_week,
        'time': card.get('appointment_time') or a.slot.start_time.strftime('%H:%M:%S'),
        'consultation_type': card.get('consultation_type') or a.slot.consultation_type,
        'fee': money(doctor.consultation_fee), 'status': a.status, 'status_label': a.get_status_display(),
        'note': a.patient_note, 'created_at': a.created_at.isoformat(),
        'payment_method': payment.method if payment else None,
        'payment_status': payment.get_status_display() if payment else None,
        'next_statuses': sorted(APPOINTMENT_FLOW.get(a.status, ())),
        'patient_id': a.patient_id, 'updates': updates_for(RequestUpdate.Kind.APPOINTMENT, a.pk),
    }


def lab_row(b):
    offering = b.slot.offering
    return {
        'id': b.pk, 'patient': person(b.patient), 'patient_username': b.patient.get_username(),
        'test': offering.test.name, 'center': offering.center.name, 'starts_at': b.slot.starts_at.isoformat(),
        'collection_method': b.collection_method, 'address': b.address, 'fee': money(b.fee),
        'status': b.status, 'status_label': b.get_status_display(), 'created_at': b.created_at.isoformat(),
        'has_report': LabReport.objects.filter(booking_id=b.pk).exists(),
        'payment_method': b.batch_payment.method if b.batch_payment_id else None,
        'next_statuses': sorted(LAB_FLOW.get(b.status, ())),
        'day': local_day(b.slot.starts_at), 'time': local_time(b.slot.starts_at),
        'patient_id': b.patient_id, 'updates': updates_for(RequestUpdate.Kind.LAB, b.pk),
    }


def order_row(o):
    items = o.items if isinstance(o.items, list) else []
    return {
        'id': o.pk, 'patient': person(o.patient), 'patient_username': o.patient.get_username(),
        'items': [{'name': str(i.get('name', '')), 'quantity': i.get('quantity')} for i in items if isinstance(i, dict)],
        'item_count': sum(int(i.get('quantity') or 0) for i in items if isinstance(i, dict)),
        'total': money(o.total), 'delivery_address': o.delivery_address, 'note': o.customer_note,
        'status': o.status, 'status_label': o.get_status_display(), 'created_at': o.created_at.isoformat(),
        'payment_method': o.payment.method, 'payment_status': o.payment.get_status_display(),
        'next_statuses': sorted(ORDER_FLOW.get(o.status, ())),
        'patient_id': o.patient_id, 'updates': updates_for(RequestUpdate.Kind.ORDER, o.pk),
    }


def doctor_row(d):
    return {
        'id': d.pk, 'full_name': d.full_name, 'specialty': d.specialty, 'hospital': d.hospital,
        'qualifications': d.qualifications, 'experience_years': d.experience_years,
        'consultation_fee': money(d.consultation_fee), 'rating': str(d.rating) if d.rating is not None else None,
        'rating_count': d.rating_count, 'is_active': d.is_active, 'photo_url': d.photo_url,
        'appointments': getattr(d, 'appointment_total', None), 'slots': getattr(d, 'slot_total', None),
    }


def medicine_row(m, request=None):
    image = m.image.url if m.image else None
    if image and request is not None:
        image = request.build_absolute_uri(image)
    return {
        'id': m.pk, 'name': m.name, 'generic_name': m.generic_name, 'category': m.category.name,
        'price': money(m.price), 'in_stock': m.in_stock, 'requires_prescription': m.requires_prescription,
        'manufacturer': m.manufacturer, 'dosage_form': m.dosage_form, 'image_url': image,
    }


# ------------------------------------------------------------------ dashboard

class AdminDashboardView(PrivateView):
    authentication_classes = [AdminAuthentication]
    permission_classes = [IsAuthenticated]

    def get(self, request):
        user = request.user
        now = timezone.now()
        today = timezone.localdate()
        week_ago = now - timedelta(days=7)
        start = today - timedelta(days=13)
        days = [start + timedelta(days=i) for i in range(14)]
        trend = {d.isoformat(): {'date': d.isoformat(), 'appointments': 0, 'lab_bookings': 0, 'orders': 0} for d in days}
        kpis, sections, recent, alerts = {}, {}, {}, []

        def fill_trend(queryset, key):
            rows = (queryset.filter(created_at__date__gte=start).annotate(day=TruncDate('created_at'))
                    .values('day').annotate(n=Count('pk')))
            for row in rows:
                if row['day'] and row['day'].isoformat() in trend:
                    trend[row['day'].isoformat()][key] = row['n']

        if can(user, User):
            patients = User.objects.filter(is_staff=False, is_superuser=False)
            kpis['patients'] = patients.count()
            kpis['new_patients_7d'] = patients.filter(date_joined__gte=week_ago).count()
            kpis['active_patients'] = patients.filter(is_active=True).count()

        if can(user, Doctor):
            kpis['doctors_active'] = Doctor.objects.filter(is_active=True).count()
            kpis['doctors_total'] = Doctor.objects.count()
            sections['specialties'] = list(
                Doctor.objects.filter(is_active=True).values('specialty').annotate(doctors=Count('pk'))
                .order_by('-doctors', 'specialty')[:8])

        if can(user, Appointment):
            appointments = Appointment.objects.all()
            sections['appointment_status'] = status_counts(appointments, Appointment.STATUS_CHOICES)
            kpis['appointments_total'] = appointments.count()
            kpis['appointments_pending'] = sections['appointment_status'].get('pending', 0)
            kpis['appointments_7d'] = appointments.filter(created_at__gte=week_ago).count()
            today_iso = today.isoformat()
            kpis['appointments_today'] = appointments.filter(
                status__in=('pending', 'confirmed'), patient_card__appointment_date=today_iso).count()
            fill_trend(appointments, 'appointments')
            sections['top_specialties'] = list(
                appointments.exclude(doctor__isnull=True).values('doctor__specialty')
                .annotate(appointments=Count('pk')).order_by('-appointments')[:6])
            sections['top_doctors'] = list(
                appointments.exclude(doctor__isnull=True).values('doctor_id', 'doctor__full_name', 'doctor__specialty')
                .annotate(appointments=Count('pk')).order_by('-appointments')[:5])
            recent['appointments'] = [appointment_row(a) for a in appointments.select_related(
                'patient', 'doctor', 'slot__doctor').order_by('-created_at')[:6]]
            if kpis['appointments_pending']:
                alerts.append({'level': 'warning', 'section': 'appointments',
                               'message': f"{kpis['appointments_pending']} appointment(s) waiting for confirmation"})

        if can(user, LabBooking):
            bookings = LabBooking.objects.all()
            sections['lab_status'] = status_counts(bookings, LabBooking.Status.choices)
            kpis['lab_bookings_total'] = bookings.count()
            kpis['lab_pending'] = sections['lab_status'].get('pending', 0)
            kpis['lab_in_progress'] = sections['lab_status'].get('confirmed', 0) + sections['lab_status'].get('processing', 0)
            kpis['lab_revenue'] = money(bookings.exclude(status__in=('declined', 'cancelled')).aggregate(s=Sum('fee'))['s'])
            fill_trend(bookings, 'lab_bookings')
            sections['top_tests'] = list(
                bookings.values('slot__offering__test__name').annotate(bookings=Count('pk')).order_by('-bookings')[:6])
            awaiting_report = bookings.filter(status='processing').exclude(report__isnull=False).count()
            recent['lab_bookings'] = [lab_row(b) for b in bookings.select_related(
                'patient', 'slot__offering__test', 'slot__offering__center', 'batch_payment').order_by('-created_at')[:6]]
            if kpis['lab_pending']:
                alerts.append({'level': 'warning', 'section': 'labs',
                               'message': f"{kpis['lab_pending']} lab booking(s) waiting for approval"})
            if awaiting_report:
                alerts.append({'level': 'info', 'section': 'labs',
                               'message': f'{awaiting_report} processing lab booking(s) still need a report upload'})
            kpis['lab_tests_active'] = LabTest.objects.filter(active=True).count()
            kpis['centers_active'] = DiagnosticCenter.objects.filter(active=True).count()

        if can(user, MedicineOrder):
            orders = MedicineOrder.objects.all()
            sections['order_status'] = status_counts(orders, MedicineOrder.Status.choices)
            kpis['orders_total'] = orders.count()
            kpis['orders_open'] = sum(sections['order_status'].get(s, 0) for s in ('placed', 'processing', 'dispatched'))
            kpis['order_revenue'] = money(orders.exclude(status='cancelled').aggregate(s=Sum('total'))['s'])
            fill_trend(orders, 'orders')
            recent['orders'] = [order_row(o) for o in orders.select_related('patient', 'payment').order_by('-created_at')[:6]]
            if sections['order_status'].get('placed'):
                alerts.append({'level': 'warning', 'section': 'orders',
                               'message': f"{sections['order_status']['placed']} new medicine order(s) to process"})

        if can(user, Medicine):
            kpis['medicines_total'] = Medicine.objects.count()
            kpis['medicines_out_of_stock'] = Medicine.objects.filter(in_stock=False).count()
            if kpis['medicines_out_of_stock']:
                alerts.append({'level': 'info', 'section': 'medicines',
                               'message': f"{kpis['medicines_out_of_stock']} medicine(s) are out of stock"})

        if can(user, Payment):
            payments = Payment.objects.all()
            kpis['payments_recorded'] = money(payments.aggregate(s=Sum('amount'))['s'])
            sections['payments_by_source'] = [
                {'source': row['source'], 'count': row['n'], 'amount': money(row['amount'])}
                for row in payments.values('source').annotate(n=Count('pk'), amount=Sum('amount')).order_by('source')]
            sections['payments_by_method'] = [
                {'method': row['method'], 'count': row['n'], 'amount': money(row['amount'])}
                for row in payments.values('method').annotate(n=Count('pk'), amount=Sum('amount')).order_by('method')]

        if can(user, ChatSession):
            kpis['ai_sessions'] = ChatSession.objects.count()
            kpis['ai_messages_7d'] = ChatMessage.objects.filter(created_at__gte=week_ago, role='user').count()

        return Response({
            'username': user.get_username(), 'display_name': person(user), 'generated_at': now.isoformat(),
            'kpis': kpis, 'sections': sections, 'trend': list(trend.values()), 'recent': recent, 'alerts': alerts,
        })


# ------------------------------------------------------------------ management lists

class AdminAppointmentsView(AdminView):
    model = Appointment

    def get(self, request):
        rows = Appointment.objects.select_related('patient', 'doctor', 'slot__doctor').order_by('-created_at')
        status = request.query_params.get('status')
        if status:
            rows = rows.filter(status=status)
        q = (request.query_params.get('q') or '').strip()
        if q:
            rows = rows.filter(Q(doctor__full_name__icontains=q) | Q(patient__username__icontains=q) |
                               Q(patient__first_name__icontains=q) | Q(patient__last_name__icontains=q) |
                               Q(doctor__specialty__icontains=q) | (Q(pk=int(q)) if q.isdigit() else Q()))
        return Response({'results': [appointment_row(a) for a in rows[:limit_from(request)]], 'count': rows.count()})


class AdminAppointmentDetailView(AdminView):
    model = Appointment

    @transaction.atomic
    def patch(self, request, pk):
        row = Appointment.objects.select_for_update().filter(pk=pk).first()
        if row is None:
            raise NotFound('Appointment not found.')
        apply_change(request, row, APPOINTMENT_FLOW, RequestUpdate.Kind.APPOINTMENT, 'An appointment')
        row = Appointment.objects.select_related('patient', 'doctor', 'slot__doctor').get(pk=pk)
        return Response(appointment_row(row))


class AdminLabBookingsView(AdminView):
    model = LabBooking

    def get(self, request):
        rows = LabBooking.objects.select_related('patient', 'slot__offering__test', 'slot__offering__center',
                                                 'batch_payment').order_by('-created_at')
        status = request.query_params.get('status')
        if status:
            rows = rows.filter(status=status)
        q = (request.query_params.get('q') or '').strip()
        if q:
            rows = rows.filter(Q(slot__offering__test__name__icontains=q) | Q(slot__offering__center__name__icontains=q) |
                               Q(patient__username__icontains=q) | Q(patient__first_name__icontains=q) |
                               (Q(pk=int(q)) if q.isdigit() else Q()))
        return Response({'results': [lab_row(b) for b in rows[:limit_from(request)]], 'count': rows.count()})


class AdminLabBookingDetailView(AdminView):
    model = LabBooking

    @transaction.atomic
    def patch(self, request, pk):
        row = LabBooking.objects.select_for_update().filter(pk=pk).first()
        if row is None:
            raise NotFound('Lab booking not found.')
        apply_change(request, row, LAB_FLOW, RequestUpdate.Kind.LAB, 'A booking')
        row = LabBooking.objects.select_related('patient', 'slot__offering__test', 'slot__offering__center',
                                                'batch_payment').get(pk=pk)
        return Response(lab_row(row))


class AdminOrdersView(AdminView):
    model = MedicineOrder

    def get(self, request):
        rows = MedicineOrder.objects.select_related('patient', 'payment').order_by('-created_at')
        status = request.query_params.get('status')
        if status:
            rows = rows.filter(status=status)
        q = (request.query_params.get('q') or '').strip()
        if q:
            rows = rows.filter(Q(patient__username__icontains=q) | Q(patient__first_name__icontains=q) |
                               Q(delivery_address__icontains=q) | (Q(pk=int(q)) if q.isdigit() else Q()))
        return Response({'results': [order_row(o) for o in rows[:limit_from(request)]], 'count': rows.count()})


class AdminOrderDetailView(AdminView):
    model = MedicineOrder

    @transaction.atomic
    def patch(self, request, pk):
        row = MedicineOrder.objects.select_for_update().filter(pk=pk).first()
        if row is None:
            raise NotFound('Order not found.')
        apply_change(request, row, ORDER_FLOW, RequestUpdate.Kind.ORDER, 'An order')
        return Response(order_row(MedicineOrder.objects.select_related('patient', 'payment').get(pk=pk)))


class AdminDoctorsView(AdminView):
    model = Doctor

    def get(self, request):
        rows = Doctor.objects.annotate(appointment_total=Count('appointments', distinct=True),
                                       slot_total=Count('slots', distinct=True)).order_by('full_name')
        q = (request.query_params.get('q') or '').strip()
        if q:
            rows = rows.filter(Q(full_name__icontains=q) | Q(specialty__icontains=q) | Q(hospital__icontains=q))
        active = request.query_params.get('active')
        if active in ('true', 'false'):
            rows = rows.filter(is_active=active == 'true')
        return Response({'results': [doctor_row(d) for d in rows[:limit_from(request, 100)]], 'count': rows.count()})


class AdminDoctorDetailView(AdminView):
    model = Doctor

    def patch(self, request, pk):
        doctor = Doctor.objects.filter(pk=pk).first()
        if doctor is None:
            raise NotFound('Doctor not found.')
        fields = []
        if 'is_active' in request.data:
            if not isinstance(request.data['is_active'], bool):
                raise ValidationError({'is_active': 'Use true or false.'})
            doctor.is_active = request.data['is_active']
            fields.append('is_active')
        if 'consultation_fee' in request.data:
            try:
                fee = Decimal(str(request.data['consultation_fee']))
                if not fee.is_finite() or fee < 0 or fee > Decimal('999999.99'):
                    raise ValueError
            except Exception:
                raise ValidationError({'consultation_fee': 'Enter a valid fee.'}) from None
            doctor.consultation_fee = fee.quantize(Decimal('0.01'))
            fields.append('consultation_fee')
        if not fields:
            raise ValidationError({'detail': 'Nothing to update.'})
        doctor.save(update_fields=fields)
        doctor = Doctor.objects.annotate(appointment_total=Count('appointments', distinct=True),
                                         slot_total=Count('slots', distinct=True)).get(pk=pk)
        return Response(doctor_row(doctor))


class AdminMedicinesView(AdminView):
    model = Medicine

    def get(self, request):
        rows = Medicine.objects.select_related('category').order_by('name')
        q = (request.query_params.get('q') or '').strip()
        if q:
            rows = rows.filter(Q(name__icontains=q) | Q(generic_name__icontains=q) | Q(manufacturer__icontains=q))
        stock = request.query_params.get('stock')
        if stock in ('in', 'out'):
            rows = rows.filter(in_stock=stock == 'in')
        return Response({'results': [medicine_row(m, request) for m in rows[:limit_from(request, 100)]],
                         'count': rows.count()})


class AdminMedicineDetailView(AdminView):
    model = Medicine

    def patch(self, request, pk):
        medicine = Medicine.objects.select_related('category').filter(pk=pk).first()
        if medicine is None:
            raise NotFound('Medicine not found.')
        fields = []
        if 'in_stock' in request.data:
            if not isinstance(request.data['in_stock'], bool):
                raise ValidationError({'in_stock': 'Use true or false.'})
            medicine.in_stock = request.data['in_stock']
            fields.append('in_stock')
        if 'price' in request.data:
            try:
                price = Decimal(str(request.data['price']))
                if not price.is_finite() or price < 0 or price > Decimal('999999.99'):
                    raise ValueError
            except Exception:
                raise ValidationError({'price': 'Enter a valid price.'}) from None
            medicine.price = price.quantize(Decimal('0.01'))
            fields.append('price')
        if not fields:
            raise ValidationError({'detail': 'Nothing to update.'})
        medicine.save(update_fields=fields)
        return Response(medicine_row(medicine, request))


class AdminPatientsView(AdminView):
    model = User

    def get(self, request):
        rows = (User.objects.filter(is_staff=False, is_superuser=False)
                .select_related('health_profile')
                .annotate(appointment_total=Count('appointments', distinct=True),
                          lab_total=Count('lab_bookings', distinct=True))
                .order_by('-date_joined'))
        q = (request.query_params.get('q') or '').strip()
        if q:
            rows = rows.filter(Q(username__icontains=q) | Q(first_name__icontains=q) | Q(last_name__icontains=q) |
                               Q(email__icontains=q) | Q(health_profile__phone_number__icontains=q))
        results = []
        for u in rows[:limit_from(request)]:
            profile = getattr(u, 'health_profile', None)
            results.append({
                'id': u.pk, 'name': person(u), 'username': u.get_username(), 'email': u.email,
                'phone': profile.phone_number if profile else '', 'gender': profile.gender if profile else '',
                'blood_group': profile.blood_group if profile else '', 'age': profile.age if profile else None,
                'joined': u.date_joined.isoformat(), 'is_active': u.is_active,
                'appointments': u.appointment_total, 'lab_bookings': u.lab_total,
                'orders': MedicineOrder.objects.filter(patient=u).count(),
            })
        return Response({'results': results, 'count': rows.count()})




# ------------------------------------------------------------------ lab reports (send results to the patient)

class AdminLabReportView(AdminView):
    """POST /api/admin/lab-bookings/<pk>/report/ — upload the PDF result and complete the booking."""
    model = LabBooking
    parser_classes = [MultiPartParser, FormParser, JSONParser]

    @transaction.atomic
    def post(self, request, pk):
        booking = LabBooking.objects.select_for_update().filter(pk=pk).first()
        if booking is None:
            raise NotFound('Lab booking not found.')
        if booking.status not in ('confirmed', 'processing', 'completed'):
            raise ValidationError({'detail': 'Confirm the booking before sending a report.'})
        upload = request.FILES.get('pdf')
        summary = request.data.get('summary', '') or ''
        if not isinstance(summary, str) or len(summary) > 4000:
            raise ValidationError({'summary': 'Write at most 4000 characters.'})
        report = LabReport.objects.filter(booking=booking).first()
        if upload is None and report is None:
            raise ValidationError({'pdf': 'Attach the report as a PDF.'})
        if upload is not None:
            head = upload.read(5)
            upload.seek(0)
            if upload.size > 5 * 1024 * 1024 or head != b'%PDF-':
                raise ValidationError({'pdf': 'Upload a PDF of at most 5 MB.'})
        message, link = read_reply(request)
        report = report or LabReport(booking=booking)
        if upload is not None:
            report.pdf = upload.read()
            report.filename = PurePath(upload.name).name[-150:] or f'report-{booking.pk}.pdf'
        if summary.strip():
            report.summary = summary.strip()
        report.save()
        if booking.status != 'completed':
            booking.status = 'completed'
            booking.save(update_fields=['status'])
        record(patient=booking.patient, kind=RequestUpdate.Kind.LAB, reference=booking.pk, status='completed',
               message=message or 'Your lab report is ready. Open Labs to view and download it.',
               meeting_link=link, admin=request.user)
        row = LabBooking.objects.select_related('patient', 'slot__offering__test', 'slot__offering__center',
                                                'batch_payment').get(pk=pk)
        return Response(lab_row(row))


# ------------------------------------------------------------------ prescriptions (pharmacist review)

def prescription_row(p):
    data = p.extracted_data if isinstance(p.extracted_data, dict) else {}
    extracted = []
    for item in data.get('medicines') or []:
        if not isinstance(item, dict):
            continue
        med = item.get('extracted') if isinstance(item.get('extracted'), dict) else {}
        check = item.get('verification') if isinstance(item.get('verification'), dict) else {}
        extracted.append({
            'name': med.get('name'), 'strength': med.get('strength'), 'form': med.get('form'),
            'frequency': med.get('frequency_text'), 'duration': med.get('duration_text'),
            'catalogue_check': check.get('status'), 'needs_review': bool(item.get('needs_review')),
        })
    return {
        'id': p.pk, 'patient': person(p.patient), 'patient_username': p.patient.get_username(),
        'patient_id': p.patient_id, 'status': p.status, 'status_label': p.get_status_display(),
        'created_at': p.created_at.isoformat(), 'error': p.error_message,
        'extracted': extracted,
        'saved_medicines': [f'{m.name} {m.strength}'.strip() for m in p.medicines.all()],
        'warnings': [w for w in data.get('warnings') or [] if isinstance(w, str)][:5],
        'needs_review': any(m['needs_review'] for m in extracted),
        'updates': updates_for(RequestUpdate.Kind.PRESCRIPTION, p.pk),
        'next_statuses': [],
    }


class AdminPrescriptionsView(AdminView):
    model = Prescription

    def get(self, request):
        rows = Prescription.objects.select_related('patient').prefetch_related('medicines').order_by('-created_at')
        status = request.query_params.get('status')
        if status:
            rows = rows.filter(status=status)
        q = (request.query_params.get('q') or '').strip()
        if q:
            rows = rows.filter(Q(patient__username__icontains=q) | Q(patient__first_name__icontains=q) |
                               (Q(pk=int(q)) if q.isdigit() else Q()))
        return Response({'results': [prescription_row(p) for p in rows[:limit_from(request)]], 'count': rows.count()})


class AdminPrescriptionDetailView(AdminView):
    """PATCH {message} — send a pharmacist note about an uploaded prescription."""
    model = Prescription

    def patch(self, request, pk):
        row = Prescription.objects.select_related('patient').filter(pk=pk).first()
        if row is None:
            raise NotFound('Prescription not found.')
        message, link = read_reply(request)
        if not message:
            raise ValidationError({'message': 'Write a note for the patient.'})
        record(patient=row.patient, kind=RequestUpdate.Kind.PRESCRIPTION, reference=row.pk,
               message=message, meeting_link=link, admin=request.user)
        return Response(prescription_row(Prescription.objects.select_related('patient')
                                         .prefetch_related('medicines').get(pk=pk)))


# ------------------------------------------------------------------ doctor weekly schedules (weekday + time, no dates)

def slot_row(slot):
    return {
        'id': slot.pk, 'doctor_id': slot.doctor_id, 'day_of_week': slot.day_of_week,
        'start_time': slot.start_time.strftime('%H:%M:%S'),
        'end_time': slot.end_time.strftime('%H:%M:%S') if slot.end_time else None,
        'consultation_type': slot.consultation_type,
        'booked': getattr(slot, 'active_total', 0) > 0,
        'appointments': getattr(slot, 'appointment_total', 0),
    }


def parse_clock(value, field, required=True):
    if value in (None, ''):
        if required:
            raise ValidationError({field: 'Enter a time such as 09:30.'})
        return None
    try:
        return time.fromisoformat(str(value).strip())
    except ValueError:
        raise ValidationError({field: 'Enter a time such as 09:30.'}) from None


def doctor_slots(doctor_id):
    rows = (DoctorSlot.objects.filter(doctor_id=doctor_id)
            .annotate(appointment_total=Count('appointments', distinct=True),
                      active_total=Count('appointments', filter=Q(appointments__status__in=('pending', 'confirmed')),
                                         distinct=True)))
    return sorted((slot_row(s) for s in rows),
                  key=lambda r: (WEEKDAYS.index(r['day_of_week']) if r['day_of_week'] in WEEKDAYS else 9,
                                 r['start_time'], r['consultation_type']))


class AdminDoctorSlotsView(AdminView):
    """GET / POST /api/admin/doctors/<pk>/slots/ — repeating weekday schedules."""
    model = Doctor

    def get(self, request, pk):
        if not Doctor.objects.filter(pk=pk).exists():
            raise NotFound('Doctor not found.')
        return Response({'results': doctor_slots(pk)})

    def post(self, request, pk):
        doctor = Doctor.objects.filter(pk=pk).first()
        if doctor is None:
            raise NotFound('Doctor not found.')
        day = request.data.get('day_of_week')
        if day not in WEEKDAYS:
            raise ValidationError({'day_of_week': 'Choose a weekday.'})
        mode = request.data.get('consultation_type')
        if mode not in ('video', 'physical'):
            raise ValidationError({'consultation_type': 'Choose video or physical.'})
        start = parse_clock(request.data.get('start_time'), 'start_time')
        end = parse_clock(request.data.get('end_time'), 'end_time', required=False)
        if end is not None and end <= start:
            raise ValidationError({'end_time': 'End time must be after the start time.'})
        if DoctorSlot.objects.filter(doctor=doctor, day_of_week=day, start_time=start, consultation_type=mode).exists():
            raise ValidationError({'detail': 'This weekly slot already exists.'})
        DoctorSlot.objects.create(doctor=doctor, day_of_week=day, start_time=start, end_time=end,
                                  consultation_type=mode)
        return Response({'results': doctor_slots(pk)}, status=201)


class AdminDoctorSlotDetailView(AdminView):
    model = Doctor

    def delete(self, request, pk):
        slot = DoctorSlot.objects.filter(pk=pk).first()
        if slot is None:
            raise NotFound('Slot not found.')
        if slot.appointments.exists():
            raise ValidationError({'detail': 'This slot has appointment history, so it cannot be deleted.'})
        doctor_id = slot.doctor_id
        slot.delete()
        return Response({'results': doctor_slots(doctor_id)})
