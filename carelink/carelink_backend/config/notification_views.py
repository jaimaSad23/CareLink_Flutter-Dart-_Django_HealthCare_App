from rest_framework.exceptions import ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from doctors.models import Appointment
from labs.models import LabBooking, PatientNotificationRead
from patients.authentication import PatientAuthentication
from medicines.cart_models import MedicineOrder
from portal.models import RequestUpdate


def patient_events(patient):
    events = []

    def add(key, title, message, created_at):
        events.append({'id': key, 'title': title, 'message': message,
                       'created_at': created_at.isoformat()})

    for booking in LabBooking.objects.filter(patient=patient).select_related(
            'slot__offering__test', 'slot__offering__center', 'report').defer('report__pdf').order_by('-created_at')[:100]:
        report = getattr(booking, 'report', None)
        has_report = booking.status == LabBooking.Status.COMPLETED and report is not None
        key = f'lab:{booking.pk}:{booking.status}'
        if has_report:
            key += ':' + report.uploaded_at.isoformat()
        add(key, 'Lab report available' if has_report else 'Lab booking update',
            f'{booking.slot.offering.test.name}: {booking.get_status_display()}.',
            report.uploaded_at if has_report else booking.created_at)

    for appointment in Appointment.objects.filter(patient=patient).select_related(
            'doctor', 'slot__doctor').order_by('-created_at')[:100]:
        doctor = appointment.doctor or appointment.slot.doctor
        slot = appointment.slot
        when = f' ({slot.day_of_week} {slot.start_time:%I:%M %p})' if slot.day_of_week else ''
        add(f'doctor:{appointment.pk}:{appointment.status}', 'Appointment update',
            f'{doctor.full_name}{when}: {appointment.get_status_display()}.', appointment.created_at)

    for order in MedicineOrder.objects.filter(patient=patient).order_by('-created_at')[:100]:
        if order.status == MedicineOrder.Status.PLACED:
            add(f'medicine:{order.pk}:recorded', 'Order request recorded',
                f'Order #{order.pk} is recorded. Delivery is subject to confirmation.', order.created_at)
        else:
            add(f'medicine:{order.pk}:{order.status}', 'Medicine order update',
                f'Order #{order.pk}: {order.get_status_display()}.', order.created_at)

    # Messages, video links and results sent from the admin portal.
    subjects = {
        RequestUpdate.Kind.APPOINTMENT: 'appointment', RequestUpdate.Kind.LAB: 'lab booking',
        RequestUpdate.Kind.ORDER: 'medicine order', RequestUpdate.Kind.PRESCRIPTION: 'prescription',
    }
    for update in RequestUpdate.objects.filter(patient=patient).exclude(message='', meeting_link='')[:100]:
        subject = subjects.get(update.kind, 'request')
        text = update.message or 'A video consultation link is ready.'
        if update.meeting_link:
            text += f'\nJoin link: {update.meeting_link}'
        add(f'reply:{update.pk}', f'CareLink reply about your {subject} #{update.reference}', text, update.created_at)
        events[-1].update({'kind': update.kind, 'reference': update.reference,
                           'meeting_link': update.meeting_link or None})

    events.sort(key=lambda event: event['created_at'], reverse=True)
    return events[:100]


class PatientNotificationsView(APIView):
    authentication_classes = [PatientAuthentication]
    permission_classes = [IsAuthenticated]

    def get(self, request):
        from config.fast_cache import cached_events
        events = [dict(event) for event in cached_events(request.user.pk, lambda: patient_events(request.user))]
        read_keys = set(PatientNotificationRead.objects.filter(
            patient=request.user, event_key__in=[event['id'] for event in events]
        ).values_list('event_key', flat=True))
        for event in events:
            event['unread'] = event['id'] not in read_keys
        return Response({'notifications': events, 'unread_count': sum(event['unread'] for event in events)})

    def post(self, request):
        keys = request.data.get('ids')
        if not isinstance(keys, list) or len(keys) > 100 or any(not isinstance(key, str) or len(key) > 120 for key in keys):
            raise ValidationError({'ids': 'Provide up to 100 notification references.'})
        allowed = {event['id'] for event in patient_events(request.user)}
        PatientNotificationRead.objects.bulk_create([
            PatientNotificationRead(patient=request.user, event_key=key)
            for key in set(keys) & allowed
        ], ignore_conflicts=True)
        return self.get(request)

    def finalize_response(self, request, response, *args, **kwargs):
        response = super().finalize_response(request, response, *args, **kwargs)
        response['Cache-Control'] = 'private, no-store'
        return response
