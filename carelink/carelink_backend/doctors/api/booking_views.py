"""CareLink: weekly doctor slots and single-patient local booking.

Use your existing Django URL configuration to register both views.
Patients select a repeating weekday. For each booking Django resolves
the next matching calendar occurrence in Bangladesh local time (+06:00).
The concrete date is saved inside the patient_card JSON.
"""

from datetime import datetime, time, timedelta, timezone as datetime_timezone
import os

from django.conf import settings
from django.contrib.auth import get_user_model

from django.utils import timezone

from django.db import IntegrityError, transaction
from django.db.models import Exists, OuterRef
from rest_framework import permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView

from ..models import Appointment, DoctorSlot
from payments.models import Payment
from payments.services import parse_selection, create_payment, payment_receipt


WEEKDAYS = (
    "Monday", "Tuesday", "Wednesday", "Thursday",
    "Friday", "Saturday", "Sunday",
)
ACTIVE_STATUSES = ("pending", "confirmed")
BANGLADESH_TIMEZONE = datetime_timezone(timedelta(hours=6))


def next_appointment_datetime(weekday, start_time, *, current_time=None):
    """Return the next occurrence of the selected weekday/time in Dhaka.

    If the matching weekday is today and the slot time has not passed,
    use today. If its time has passed, use the following week.
    Always returns a timezone-aware datetime with +06:00 offset.
    """
    if weekday not in WEEKDAYS:
        raise ValueError("Invalid weekday")

    now = (current_time or timezone.now()).astimezone(BANGLADESH_TIMEZONE)
    day_offset = (WEEKDAYS.index(weekday) - now.weekday()) % 7
    chosen_date = now.date() + timedelta(days=day_offset)
    appointment_time = start_time if isinstance(start_time, time) else time.fromisoformat(str(start_time))
    planned = datetime.combine(chosen_date, appointment_time, tzinfo=BANGLADESH_TIMEZONE)
    if planned <= now:
        planned += timedelta(days=7)
    return planned


def _fixed_patient():
    """Find the fixed local patient; never trust an ID supplied by Flutter.

    CARELINK_FIXED_PATIENT_ID pins bookings to one account. If it is not
    configured, accept the single active non-staff account, if exactly one
    exists. Never silently select among multiple patients.
    """
    User = get_user_model()
    eligible = User.objects.filter(is_active=True, is_staff=False, is_superuser=False)
    configured_id = os.environ.get("CARELINK_FIXED_PATIENT_ID", "").strip()
    if configured_id:
        try:
            return eligible.filter(pk=int(configured_id)).first()
        except ValueError:
            return None
    ids = list(eligible.values_list("pk", flat=True)[:2])
    if len(ids) == 1:
        return eligible.get(pk=ids[0])
    return None


def _clock(value):
    """Convert a model TimeField value to a stable HH:MM:SS string."""
    if isinstance(value, time):
        return value.strftime("%H:%M:%S")
    return time.fromisoformat(str(value)).strftime("%H:%M:%S")


class DoctorWeeklySlotsView(APIView):
    """GET /api/doctors/<doctor_id>/slots/ (unbooked weekly schedules)."""

    permission_classes = [permissions.AllowAny]

    def get(self, request, doctor_id):
        slots = DoctorSlot.objects.filter(
            doctor_id=doctor_id,
            doctor__is_active=True,
        ).exclude(
            day_of_week__isnull=True,
        ).exclude(
            day_of_week="",
        )

        # An existing active appointment blocks the weekly slot.
        # This matches unique_active_booking_per_slot on doctor_appointment.
        active_booking = Appointment.objects.filter(
            slot_id=OuterRef("pk"),
            status__in=ACTIVE_STATUSES,
        )
        slots = slots.annotate(
            has_active_booking=Exists(active_booking)
        ).filter(has_active_booking=False)

        # Support older CareLink versions with an is_booked column.
        if any(field.name == "is_booked" for field in DoctorSlot._meta.concrete_fields):
            slots = slots.filter(is_booked=False)

        records = []
        for slot in slots:
            if slot.day_of_week not in WEEKDAYS:
                continue
            records.append({
                "id": slot.pk,
                "doctor_id": slot.doctor_id,
                "day_of_week": slot.day_of_week,
                "start_time": _clock(slot.start_time),
                "end_time": _clock(slot.end_time) if getattr(slot, "end_time", None) else None,
                "consultation_type": slot.consultation_type,
            })

        records.sort(key=lambda item: (
            WEEKDAYS.index(item["day_of_week"]),
            item["start_time"],
            item["consultation_type"],
        ))
        return Response(records)


def _appointment_response(appointment, payment, *, replay=False):
    return Response({
        "appointment_id": appointment.pk,
        "patient_id": appointment.patient_id,
        "doctor_id": appointment.doctor_id,
        "slot_id": appointment.slot_id,
        "status": appointment.status,
        "created_at": appointment.created_at.isoformat(),
        "patient_card": {**appointment.patient_card, "status": appointment.status},
        **payment_receipt(payment),
    }, status=status.HTTP_200_OK if replay else status.HTTP_201_CREATED)


class AppointmentConfirmView(APIView):
    """POST /api/appointments/confirm/ -> saved patient_card receipt.

    Local development ONLY: always book as the one configured patient,
    without any Flutter login, token, or user-controlled patient_id.
    """

    authentication_classes = []  # Do not require a Session/Token/JWT.
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        # Never expose anonymous booking on a production deployment.
        if not settings.DEBUG:
            return Response(
                {"detail": "Single-patient guest booking is disabled in production."},
                status=status.HTTP_403_FORBIDDEN,
            )

        patient = _fixed_patient()
        if patient is None:
            return Response(
                {"detail": (
                    "No unique fixed patient is configured. Set "
                    "CARELINK_FIXED_PATIENT_ID to an active non-staff user ID "
                    "in your backend .env and restart Django."
                )},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        try:
            slot_id = int(request.data.get("slot"))
        except (ValueError, TypeError):
            return Response({"slot": "A valid slot ID is required."}, status=400)
        if slot_id < 1:
            return Response({"slot": "A valid slot ID is required."}, status=400)

        note = str(request.data.get("patient_note") or "").strip()
        if len(note) > 1000:
            return Response({"patient_note": "Use at most 1000 characters."}, status=400)

        try:
            selection = parse_selection(request.data)
        except ValueError as exc:
            return Response({"detail": str(exc)}, status=400)

        try:
            with transaction.atomic():
                slot = (
                    DoctorSlot.objects.select_for_update()
                    .select_related("doctor")
                    .get(pk=slot_id)
                )
                # Retries after a lost response return the original appointment,
                # rather than booking the slot or creating payment twice.
                previous = Payment.objects.filter(checkout_id=selection.checkout_id).first()
                if previous is not None:
                    if (previous.patient_id != patient.pk or previous.source != Payment.Source.DOCTOR
                            or previous.method != selection.method
                            or previous.wallet_provider != selection.wallet_provider
                            or previous.amount != selection.expected_amount):
                        return Response({"detail": "Checkout reference already used."}, status=409)
                    prior = Appointment.objects.filter(pk=previous.source_reference, patient=patient,
                                                       slot=slot, patient_note=note).first()
                    if prior is None:
                        return Response({"detail": "Checkout reference already used."}, status=409)
                    return _appointment_response(prior, previous, replay=True)

                if slot.doctor.consultation_fee != selection.expected_amount:
                    return Response({"detail": "The consultation fee has changed. Refresh the doctor page and try again."}, status=409)
                if slot.doctor.consultation_fee < 0:
                    return Response({"detail": "The consultation fee is invalid."}, status=400)
                if not slot.doctor.is_active:
                    return Response({"detail": "This doctor is unavailable."}, status=400)
                if slot.day_of_week not in WEEKDAYS:
                    return Response({"detail": "This doctor slot has no valid weekday."}, status=400)

                if Appointment.objects.filter(
                    slot=slot, status__in=ACTIVE_STATUSES
                ).exists():
                    return Response({"detail": "This weekly slot is already booked."}, status=409)

                has_booked_field = any(
                    field.name == "is_booked" for field in DoctorSlot._meta.concrete_fields
                )
                if has_booked_field and slot.is_booked:
                    return Response({"detail": "This weekly slot is already booked."}, status=409)

                # Resolve the concrete next date at booking time, on the server.
                appointment_at = next_appointment_datetime(
                    slot.day_of_week, slot.start_time
                )

                appointment = Appointment.objects.create(
                    patient=patient,
                    doctor=slot.doctor,
                    slot=slot,
                    patient_note=note,
                    status="pending",
                )
                payment = create_payment(
                    selection=selection, patient=patient, source=Payment.Source.DOCTOR,
                    reference=appointment.pk, amount=slot.doctor.consultation_fee,
                )
                patient_name = (
                    patient.get_full_name().strip()
                    or patient.get_username()
                )

                patient_card = {
                    "appointment_id": appointment.pk,
                    "patient_id": patient.pk,
                    "patient_name": patient_name,
                    "doctor_id": slot.doctor.pk,
                    "doctor_name": slot.doctor.full_name,
                    "specialty": slot.doctor.specialty,
                    "hospital": slot.doctor.hospital,
                    "slot_id": slot.pk,
                    "day_of_week": slot.day_of_week,
                    "appointment_date": appointment_at.date().isoformat(),
                    "appointment_timestamp": appointment_at.isoformat(),
                    "time": _clock(slot.start_time),
                    "mode": slot.consultation_type,
                    "consultation_fee": str(slot.doctor.consultation_fee),
                    "patient_note": note,
                    "status": "pending",
                    "created_at": appointment.created_at.isoformat(),
                    **payment_receipt(payment),
                }
                appointment.patient_card = patient_card
                appointment.save(update_fields=["patient_card"])

                if has_booked_field:
                    slot.is_booked = True
                    slot.save(update_fields=["is_booked"])

        except DoctorSlot.DoesNotExist:
            return Response({"detail": "Selected weekly slot does not exist."}, status=404)
        except IntegrityError:
            return Response({"detail": "This slot or checkout reference is already used. Retry the same checkout or refresh the doctor page."}, status=409)

        return _appointment_response(appointment, payment)
