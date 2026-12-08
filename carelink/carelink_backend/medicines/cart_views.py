from decimal import Decimal, ROUND_HALF_UP

from django.contrib.auth import get_user_model
from django.db import IntegrityError, transaction
from rest_framework.exceptions import APIException, NotFound, ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from patients.authentication import PatientAuthentication
from payments.models import Payment
from payments.services import create_payment, parse_selection, payment_receipt
from .models import Medicine, MedicineCartItem, MedicineOrder
from .cart_serializers import AddMedicineSerializer, QuantitySerializer, MedicineCheckoutSerializer


class CartConflict(APIException):
    status_code = 409
    default_detail = 'Your cart changed. Refresh and review it before checking out.'


class PatientCartView(APIView):
    authentication_classes = [PatientAuthentication]
    permission_classes = [IsAuthenticated]

    def finalize_response(self, request, response, *args, **kwargs):
        response = super().finalize_response(request, response, *args, **kwargs)
        response['Cache-Control'] = 'private, no-store'
        return response

    def lock_patient(self, request):
        return get_user_model().objects.select_for_update().get(pk=request.user.pk)

    def rows(self, patient):
        return MedicineCartItem.objects.filter(patient=patient).select_related('medicine').order_by('id')

    def item_json(self, row, request):
        medicine = row.medicine
        return {
            'id': row.pk, 'medicine_id': medicine.pk, 'name': medicine.name,
            'generic_name': medicine.generic_name, 'dosage_form': medicine.dosage_form,
            'image_url': request.build_absolute_uri(medicine.image.url) if medicine.image else '',
            'unit_price': str(medicine.price), 'quantity': row.quantity,
            'in_stock': medicine.in_stock and medicine.price >= 0,
            'requires_prescription': medicine.requires_prescription,
        }

    def cart_response(self, request):
        return Response([self.item_json(row, request) for row in self.rows(request.user)])


class MedicineCartView(PatientCartView):
    def get(self, request):
        return self.cart_response(request)

    @transaction.atomic
    def post(self, request):
        serializer = AddMedicineSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        self.lock_patient(request)
        medicine = Medicine.objects.select_for_update().filter(pk=data['medicine_id']).first()
        if medicine is None:
            raise NotFound('Medicine not found.')
        if not medicine.in_stock or medicine.price < 0:
            raise CartConflict('This medicine is unavailable.')
        row = MedicineCartItem.objects.filter(patient=request.user, medicine=medicine).first()
        if row is None:
            if self.rows(request.user).count() >= 30:
                raise ValidationError({'detail': 'A maximum of 30 different medicines can be added.'})
            MedicineCartItem.objects.create(patient=request.user, medicine=medicine, quantity=data['quantity'])
        else:
            if row.quantity + data['quantity'] > 10:
                raise ValidationError({'detail': 'Maximum quantity is 10 per medicine.'})
            row.quantity += data['quantity']
            row.save(update_fields=['quantity'])
        return self.cart_response(request)


class MedicineCartItemView(PatientCartView):
    def get_item(self, request, item_id):
        row = MedicineCartItem.objects.filter(patient=request.user, pk=item_id).first()
        if row is None:
            raise NotFound('Cart item not found.')
        return row

    @transaction.atomic
    def patch(self, request, item_id):
        serializer = QuantitySerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        self.lock_patient(request)
        row = self.get_item(request, item_id)
        row.quantity = serializer.validated_data['quantity']
        row.save(update_fields=['quantity'])
        return self.cart_response(request)

    @transaction.atomic
    def delete(self, request, item_id):
        self.lock_patient(request)
        self.get_item(request, item_id).delete()
        return self.cart_response(request)


def totals(items, promo):
    subtotal = sum((Decimal(item['unit_price']) * item['quantity'] for item in items), Decimal('0.00'))
    delivery = Decimal('0.00') if subtotal >= 500 else Decimal('50.00')
    discount = Decimal('0.00')
    if promo == 'CARELINK10':
        discount = (subtotal * Decimal('0.10')).quantize(Decimal('1'), rounding=ROUND_HALF_UP)
    elif promo == 'HEALTH50' and subtotal >= 100:
        discount = Decimal('50.00')
    return subtotal, delivery, discount, subtotal + delivery - discount


def snapshot(items):
    return sorted((int(item['id']), int(item['quantity']), Decimal(item['unit_price'])) for item in items)


def receipt(order):
    return {
        'order_id': order.pk, 'items': order.items, 'delivery_address': order.delivery_address,
        'customer_note': order.customer_note, 'promo_code': order.promo_code,
        'subtotal': str(order.subtotal), 'delivery_fee': str(order.delivery_fee),
        'discount': str(order.discount), 'total': str(order.total),
        'created_at': order.created_at.isoformat(),
        'status': order.status, 'status_label': order.get_status_display(),
        'cart_count': MedicineCartItem.objects.filter(patient=order.patient).count(),
        **payment_receipt(order.payment),
    }


class MedicineCheckoutView(PatientCartView):
    def post(self, request):
        serializer = MedicineCheckoutSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            selection = parse_selection(request.data)
        except ValueError as exc:
            raise ValidationError({'detail': str(exc)}) from exc
        data = serializer.validated_data
        try:
            with transaction.atomic():
                return self.checkout(request, data, selection)
        except IntegrityError as exc:
            raise CartConflict() from exc

    def checkout(self, request, data, selection):
        patient = self.lock_patient(request)
        previous = Payment.objects.filter(checkout_id=selection.checkout_id).first()
        if previous is not None:
            order = MedicineOrder.objects.filter(payment=previous, patient=patient).first()
            if (order is None or previous.source != Payment.Source.MEDICINE
                    or previous.method != selection.method or previous.wallet_provider != selection.wallet_provider
                    or previous.amount != selection.expected_amount
                    or snapshot(order.items) != snapshot(data['items'])
                    or order.delivery_address != data['delivery_address']
                    or order.customer_note != data['customer_note'] or order.promo_code != data['promo_code']):
                raise CartConflict('Checkout reference already used. Reopen checkout.')
            return Response(receipt(order))

        rows = list(self.rows(patient))
        # Lock catalogue rows before checking current price and availability.
        medicines = {m.pk: m for m in Medicine.objects.select_for_update().filter(
            pk__in=[row.medicine_id for row in rows]).order_by('pk')}
        if not rows or len(medicines) != len(rows):
            raise CartConflict()
        for row in rows:
            row.medicine = medicines[row.medicine_id]
        items = [self.item_json(row, request) for row in rows]
        if snapshot(items) != snapshot(data['items']):
            raise CartConflict()
        if any(not item['in_stock'] for item in items):
            raise CartConflict('Remove unavailable medicines before checkout.')
        # Require pharmacist approval before accepting prescription medicines.
        if any(item['requires_prescription'] for item in items):
            raise ValidationError({'detail': 'Prescription medicines require pharmacist approval before checkout.'})
        subtotal, delivery, discount, total = totals(items, data['promo_code'])
        try:
            payment = create_payment(selection=selection, patient=patient,
                source=Payment.Source.MEDICINE, reference=f'cart:{selection.checkout_id}', amount=total)
        except ValueError as exc:
            raise CartConflict(str(exc)) from exc
        order = MedicineOrder.objects.create(patient=patient, payment=payment, items=items,
            delivery_address=data['delivery_address'], customer_note=data['customer_note'],
            promo_code=data['promo_code'], subtotal=subtotal, delivery_fee=delivery,
            discount=discount, total=total)
        MedicineCartItem.objects.filter(patient=patient, pk__in=[row.pk for row in rows]).delete()
        return Response(receipt(order), status=201)
