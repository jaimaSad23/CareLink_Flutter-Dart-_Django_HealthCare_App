"""
models.py  ->  DATABASE TABLES.
Each class below becomes one table in PostgreSQL. Each variable becomes one column.

Catalogue tables:
    1. Category  (Pain Relief, Cough and Cold, Vitamins ...)
    2. Medicine  (Napa 500 mg, Augmentin 625 mg ...)
"""

from django.db import models


class Category(models.Model):
    name = models.CharField(max_length=50)  # example: "Pain Relief"
    icon = models.CharField(max_length=30, default="all")  # a short key, Flutter shows an icon for it

    def __str__(self):
        # This text is shown in the admin panel
        return self.name

    class Meta:
        verbose_name_plural = "Categories"  # fixes the "Categorys" spelling in the admin panel


class Medicine(models.Model):
    # ----- Fields shown on the SHOPPING page (card) -----
    name = models.CharField(max_length=100)  # "Napa 500 mg"
    generic_name = models.CharField(max_length=100)  # "Paracetamol"
    price = models.DecimalField(max_digits=8, decimal_places=2)  # 8.00
    image = models.ImageField(upload_to="medicine", blank=True)  # picture file saved in media/medicine/ (can be empty)
    in_stock = models.BooleanField(default=True)  # True = In Stock, False = Out of Stock

    # Each medicine belongs to ONE category (many medicines -> one category)
    category = models.ForeignKey(Category, on_delete=models.CASCADE, related_name="medicines")

    # ----- Extra fields shown on the DETAILS page -----
    dosage_form = models.CharField(max_length=100)  # "Tablet (Strip of 10)"
    manufacturer = models.CharField(max_length=100)  # "Beximco Pharmaceuticals"
    used_for = models.CharField(max_length=50, blank=True)  # "Fever" (small chip on details page)
    requires_prescription = models.BooleanField(default=False)  # False = "Non-prescription"
    overview = models.TextField(blank=True)  # the "Medicine Overview" paragraph
    usage_safety = models.TextField(blank=True)  # "Usage & Safety" points, ONE POINT PER LINE
    delivery_info = models.CharField(max_length=200, blank=True)  # "Same-day delivery ..."

    def __str__(self):
        return self.name


# Register cart and demo order models with the medicines app.
from .cart_models import MedicineCartItem, MedicineOrder  # noqa: E402,F401
