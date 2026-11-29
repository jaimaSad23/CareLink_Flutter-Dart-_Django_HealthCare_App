"""
serializers.py  ->  converts database rows into JSON (the text format Flutter understands).

Think of a serializer as a "translator":
    Database object  --->  JSON
"""

from rest_framework import serializers

from .models import Category, Medicine


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ["id", "name", "icon"]


# Used for the SHOPPING page (list). Only the small fields that a card needs.
class MedicineListSerializer(serializers.ModelSerializer):
    # The database column is "image"; Flutter reads it as "image_url" (a full link like http://.../media/medicine/napa.webp)
    image_url = serializers.ImageField(source="image", read_only=True)

    class Meta:
        model = Medicine
        fields = ["id", "name", "generic_name", "price", "image_url", "in_stock"]


# Used for the DETAILS page (one medicine). Sends everything.
class MedicineDetailSerializer(serializers.ModelSerializer):
    # Show the category NAME (e.g. "Pain Relief") instead of just its number
    category_name = serializers.CharField(source="category.name", read_only=True)
    image_url = serializers.ImageField(source="image", read_only=True)

    class Meta:
        model = Medicine
        fields = [
            "id",
            "name",
            "generic_name",
            "price",
            "image_url",
            "in_stock",
            "category_name",
            "dosage_form",
            "manufacturer",
            "used_for",
            "requires_prescription",
            "overview",
            "usage_safety",
            "delivery_info",
        ]
