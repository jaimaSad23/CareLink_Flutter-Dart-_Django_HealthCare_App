"""Administrator dashboard API for the CareLink Flutter app.

Every endpoint requires an administrator session (AdminAuthentication) and the matching
Django model permission (view_* to read, change_* to update). Superusers have them all.
Status changes are reflected in the patient's notifications automatically.
"""
from datetime import timedelta
from decimal import Decimal

from django.contrib.auth import get_user_model
from django.db import transaction
from django.db.models import Count, Q, Sum
from django.db.models.functions import TruncDate
from django.utils import timezone
from rest_framework.exceptions import NotFound, ValidationError
from rest_framework.permissions import BasePermission, IsAuthenticated
from rest_framework.response import Response

from ai_assistant.models import ChatMessage, ChatSession
from doctors.models import Appointment, Doctor
from labs.models import DiagnosticCenter, LabBooking, LabReport, LabTest
from medicines.cart_models import MedicineOrder
from medicines.models import Medicine
from patients.auth_views import PrivateView
from patients.authentication import AdminAuthentication
from payments.models import Payment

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
        new = request.data.get('status')
        if new not in APPOINTMENT_FLOW.get(row.status, ()):
            raise ValidationError({'status': f'An appointment that is {row.get_status_display().lower()} cannot become “{new}”.'})
        row.status = new
        row.save(update_fields=['status'])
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
        new = request.data.get('status')
        if new not in LAB_FLOW.get(row.status, ()):
            raise ValidationError({'status': f'A booking that is {row.get_status_display().lower()} cannot become “{new}”.'})
        row.status = new
        row.save(update_fields=['status'])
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
        new = request.data.get('status')
        if new not in ORDER_FLOW.get(row.status, ()):
            raise ValidationError({'status': f'An order that is {row.get_status_display().lower()} cannot become “{new}”.'})
        row.status = new
        row.save(update_fields=['status'])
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


