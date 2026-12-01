"""
urls.py (of the medicines app)  ->  connects a URL address to a view.
All these addresses start with /api/  (see carelink_backend/urls.py)
"""

from django.urls import path

from .views import CategoryListView, MedicineDetailView, MedicineListView

from .cart_views import MedicineCartView, MedicineCartItemView, MedicineCheckoutView

urlpatterns = [
    path("medicines/cart/", MedicineCartView.as_view()),
    path("medicines/cart/checkout/", MedicineCheckoutView.as_view()),
    path("medicines/cart/<int:item_id>/", MedicineCartItemView.as_view()),
    path("categories/", CategoryListView.as_view()),  # /api/categories/
    path("medicines/", MedicineListView.as_view()),  # /api/medicines/
    path("medicines/<int:pk>/", MedicineDetailView.as_view()),  # /api/medicines/5/
]
