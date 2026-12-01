from rest_framework import serializers


class AddMedicineSerializer(serializers.Serializer):
    medicine_id = serializers.IntegerField(min_value=1)
    quantity = serializers.IntegerField(min_value=1, max_value=10)


class QuantitySerializer(serializers.Serializer):
    quantity = serializers.IntegerField(min_value=1, max_value=10)


class CheckoutItemSerializer(serializers.Serializer):
    id = serializers.IntegerField(min_value=1)
    quantity = serializers.IntegerField(min_value=1, max_value=10)
    unit_price = serializers.DecimalField(max_digits=8, decimal_places=2, min_value=0)


class MedicineCheckoutSerializer(serializers.Serializer):
    items = CheckoutItemSerializer(many=True, allow_empty=False, max_length=30)
    delivery_address = serializers.CharField(max_length=500)
    customer_note = serializers.CharField(max_length=500, allow_blank=True, default='')
    promo_code = serializers.ChoiceField(choices=['CARELINK10', 'HEALTH50'], allow_blank=True, default='')
