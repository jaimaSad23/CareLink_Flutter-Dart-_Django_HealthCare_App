"""Patient-owned lab cart. One atomic checkout creates one payment and N bookings."""
from decimal import Decimal
from django.db import IntegrityError, transaction
from django.utils import timezone
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from payments.models import Payment
from payments.services import parse_selection, create_payment, payment_receipt
from .models import LabCartItem, LabSlot, LabBooking, LabOffering
from .serializers import ACTIVE, booking_data, DHAKA
from .views import PatientView, bookings
from .scheduling import resolve_weekly_slot, ScheduleConflict, weekly_for_occurrence, effective_capacity

MAX_ITEMS = 20


class CartConflict(Exception):
    pass


def lock_patient(user):
    return type(user).objects.select_for_update().get(pk=user.pk)


def cart_rows(patient):
    return LabCartItem.objects.filter(patient=patient).select_related('slot__offering__test', 'slot__offering__center')


def availability(slot, patient, method):
    o = slot.offering
    if not (slot.active and slot.starts_at > timezone.now() and o.active and o.test.active and o.center.active):
        return 'This test or time slot is no longer available.'
    if method == 'home' and not o.home_collection:
        return 'Home collection is no longer available for this test.'
    weekly = weekly_for_occurrence(slot)
    if weekly is None:
        return 'This weekly time is no longer available.'
    active = LabBooking.objects.filter(slot=slot, status__in=ACTIVE)
    if active.filter(patient=patient).exists() or active.count() >= effective_capacity(slot, weekly):
        return 'This slot is full or already booked by you.'
    return ''


def amount(slot, method):
    o = slot.offering
    return o.fee + (o.home_fee if method == 'home' else Decimal('0.00'))


def item_data(item):
    slot = item.slot
    o = slot.offering
    error = availability(slot, item.patient, item.collection_method)
    return {'id':item.pk, 'slot_id':slot.pk, 'test_name':o.test.name,
            'center_name':o.center.name, 'starts_at':slot.starts_at.astimezone(DHAKA).isoformat(),
            'collection_method':item.collection_method, 'address':item.address,
            'fee':str(o.fee), 'collection_fee':str(o.home_fee if item.collection_method=='home' else Decimal('0.00')),
            'total':str(amount(slot, item.collection_method)), 'available':not error,
            'issue':error, 'is_sample':o.center.is_sample}


def cart_data(patient):
    return [item_data(item) for item in cart_rows(patient)]


def collection(data):
    method = data.get('collection_method')
    address = data.get('address', '')
    if method not in ('center', 'home') or not isinstance(address, str) or len(address.strip()) > 300:
        raise ValidationError('Invalid collection details.')
    address = address.strip() if method == 'home' else ''
    if method == 'home' and not address:
        raise ValidationError('A collection address is required.')
    return method, address


class LabCartView(PatientView):
    def get(self, request):
        return Response(cart_data(request.user))

    def post(self, request):
        slot_id = request.data.get('slot_id')
        weekly_id = request.data.get('weekly_slot_id')
        if weekly_id is None and (type(slot_id) is not int or slot_id <= 0):
            raise ValidationError('Select a valid time slot.')
        if weekly_id is not None and slot_id is not None:
            raise ValidationError('Select only one time slot.')
        method, address = collection(request.data)
        try:
            with transaction.atomic():
                patient = lock_patient(request.user)
                if weekly_id is not None:
                    slot = resolve_weekly_slot(weekly_id, request.data.get('expected_starts_at'),
                        expected_day=request.data.get('expected_day_of_week'),
                        expected_time=request.data.get('expected_start_time'))
                else:
                    slot = LabSlot.objects.select_for_update().filter(pk=slot_id).first()
                if not slot:
                    raise CartConflict('This slot is no longer available.')
                issue = availability(slot, patient, method)
                if issue:
                    raise CartConflict(issue)
                old = LabCartItem.objects.filter(patient=patient, slot=slot).first()
                if old is None and LabCartItem.objects.filter(patient=patient).count() >= MAX_ITEMS:
                    raise ValidationError(f'A maximum of {MAX_ITEMS} tests can be added to the lab cart.')
                item, _ = LabCartItem.objects.update_or_create(patient=patient, slot=slot, defaults={'collection_method':method, 'address':address})
                rows = cart_data(patient)
                for row in rows:
                    if row['id'] == item.pk:
                        row['just_added'] = True
                return Response(rows, status=201 if old is None else 200)
        except (CartConflict, ScheduleConflict) as exc:
            return Response({'detail':str(exc)}, status=409)
        except IntegrityError:
            return Response({'detail':'Time slot conflict. Refresh and select a time again.'}, status=409)


class LabCartItemView(PatientView):
    def delete(self, request, item_id):
        with transaction.atomic():
            patient = lock_patient(request.user)
            LabCartItem.objects.filter(patient=patient, pk=item_id).delete()
            # An already-deleted item is also a successful retry.
            return Response(cart_data(patient))


def receipt(payment, rows):
    return {'bookings':[booking_data(b, payment) for b in rows], 'cart_count':LabCartItem.objects.filter(patient_id=payment.patient_id).count(), **payment_receipt(payment)}


class LabCartCheckoutView(PatientView):
    def post(self, request):
        try:
            selection = parse_selection(request.data)
        except (ValueError, TypeError) as exc:
            raise ValidationError(str(exc)) from None
        ids = request.data.get('item_ids')
        if not isinstance(ids,list) or not 1 <= len(ids) <= MAX_ITEMS or any(type(i) is not int or i <= 0 for i in ids) or len(set(ids)) != len(ids):
            raise ValidationError('Select valid, distinct cart items.')
        try:
            with transaction.atomic():
                patient = lock_patient(request.user)
                previous = Payment.objects.filter(checkout_id=selection.checkout_id).first()
                if previous:
                    if (previous.patient_id != patient.pk or previous.source != Payment.Source.LAB
                        or previous.source_reference != f'cart:{selection.checkout_id}'
                        or previous.amount != selection.expected_amount or previous.method != selection.method
                        or previous.wallet_provider != selection.wallet_provider):
                        raise CartConflict('Checkout reference belongs to a different request.')
                    rows = list(bookings(patient).filter(batch_payment=previous).order_by('id'))
                    if {b.cart_item_reference for b in rows} != set(ids):
                        raise CartConflict('Checkout reference belongs to a different cart.')
                    return Response(receipt(previous, rows))
                items = list(cart_rows(patient).filter(pk__in=ids))
                if len(items) != len(ids):
                    raise CartConflict('Your cart has changed. Refresh it before checking out.')
                # Lock all slots in stable order; the existing single booking API also locks slots.
                slots = {s.pk:s for s in LabSlot.objects.select_for_update().filter(pk__in=[i.slot_id for i in items]).order_by('pk')}
                # Use current server prices, not cart/client price snapshots.
                locked_offerings = {o.pk:o for o in LabOffering.objects.select_for_update().filter(pk__in=[s.offering_id for s in slots.values()]).order_by('pk')}
                fees = []
                for item in items:
                    slot = slots.get(item.slot_id)
                    if not slot:
                        raise CartConflict('A selected slot no longer exists.')
                    slot.offering = locked_offerings[slot.offering_id]
                    issue = availability(slot, patient, item.collection_method)
                    if issue:
                        raise CartConflict(f'{slot.offering.test.name}: {issue}')
                    fees.append(amount(slot, item.collection_method))
                total = sum(fees, Decimal('0.00'))
                if total != selection.expected_amount:
                    raise CartConflict('The total fee has changed. Return to the cart and review the updated prices.')
                payment = create_payment(selection=selection, patient=patient, source=Payment.Source.LAB,
                                         reference=f'cart:{selection.checkout_id}', amount=total)
                rows = [LabBooking.objects.create(patient=patient, slot=slots[item.slot_id],
                        collection_method=item.collection_method, address=item.address, fee=fee,
                        batch_payment=payment, cart_item_reference=item.pk) for item,fee in zip(items,fees)]
                LabCartItem.objects.filter(patient=patient, pk__in=ids).delete()
                return Response(receipt(payment, rows), status=201)
        except CartConflict as exc:
            return Response({'detail':str(exc)}, status=409)
        except IntegrityError:
            return Response({'detail':'Checkout conflict. Refresh your cart and bookings before retrying.'}, status=409)
        except ValueError as exc:
            raise ValidationError(str(exc)) from None
