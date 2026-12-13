"""
views.py  ->  the LOGIC of each API.  A view receives a request and sends back a response.

We have 3 views (= 3 APIs):
    1. CategoryListView    -> list of all categories
    2. MedicineListView    -> list of medicines (with optional search and category filter)
    3. MedicineDetailView  -> ONE medicine with full details
"""

from config.fast_cache import CachedCatalogueMixin
from django.db.models import Q
from rest_framework import generics
from rest_framework.permissions import AllowAny

from .models import Category, Medicine
from .serializers import (
    CategorySerializer,
    MedicineDetailSerializer,
    MedicineListSerializer,
)


# 1) GET /api/categories/
class CategoryListView(CachedCatalogueMixin, generics.ListAPIView):
    authentication_classes = []
    permission_classes = [AllowAny]
    queryset = Category.objects.all()
    serializer_class = CategorySerializer


# 2) GET /api/medicines/
#    GET /api/medicines/?search=para        -> search by name or generic name
#    GET /api/medicines/?category=2         -> only medicines of category number 2
#    GET /api/medicines/?search=para&category=2  -> both together
#    GET /api/medicines/?in_stock=true&min_price=10&max_price=200&sort=price_asc  -> filters
class MedicineListView(CachedCatalogueMixin, generics.ListAPIView):
    authentication_classes = []
    permission_classes = [AllowAny]
    serializer_class = MedicineListSerializer

    def get_queryset(self):
        medicines = Medicine.objects.all()  # start with ALL medicines

        # Read the values written after the "?" in the URL
        search_text = self.request.query_params.get("search")
        category_id = self.request.query_params.get("category")

        # If the user typed something in the search box, keep only the matching medicines
        #   icontains = "contains this text, ignore capital/small letters"
        #   Q(...) | Q(...) = "this OR that"
        if search_text:
            medicines = medicines.filter(
                Q(name__icontains=search_text) | Q(generic_name__icontains=search_text)
            )

        # If the user selected a category chip, keep only that category's medicines
        if category_id:
            medicines = medicines.filter(category_id=category_id)

        # ----- Filter options (sent from the Filter sheet of the app) -----
        # in_stock=true -> hide the out-of-stock medicines
        if self.request.query_params.get("in_stock") == "true":
            medicines = medicines.filter(in_stock=True)

        # min_price / max_price -> keep only medicines inside the price range
        #   gte = "greater than or equal",  lte = "less than or equal"
        min_price = self.request.query_params.get("min_price")
        max_price = self.request.query_params.get("max_price")
        if min_price:
            medicines = medicines.filter(price__gte=min_price)
        if max_price:
            medicines = medicines.filter(price__lte=max_price)

        # sort -> choose the order. The word on the left comes from the app,
        # the text on the right is the database column ("-price" = biggest first).
        sort_options = {
            "price_asc": "price",
            "price_desc": "-price",
            "name_asc": "name",
        }
        sort = self.request.query_params.get("sort")
        return medicines.order_by(sort_options.get(sort, "id"))  # no sort -> by id


# 3) GET /api/medicines/5/
class MedicineDetailView(CachedCatalogueMixin, generics.RetrieveAPIView):
    authentication_classes = []
    permission_classes = [AllowAny]
    queryset = Medicine.objects.select_related("category")
    serializer_class = MedicineDetailSerializer
