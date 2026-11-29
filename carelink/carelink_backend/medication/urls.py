# ==================================================
# MEDICATION URLS
# PURPOSE: Maps each /api/medication/... URL to its view function in views.py.
# (The /api/medication/ prefix is added in config/urls.py.)
# ==================================================

from django.urls import path

from . import views

urlpatterns = [
    # Page 1: Your Medication
    path("medicines/", views.medicine_list_create, name="medicine-list-create"),
    path("medicines/<int:medicine_id>/", views.medicine_detail, name="medicine-detail"),
    path("catalogue/search/", views.catalogue_search, name="catalogue-search"),
    # Page 2: Upload Prescription
    path("prescriptions/analyze/", views.prescription_analyze, name="prescription-analyze"),
    path("prescriptions/<int:prescription_id>/confirm/", views.prescription_confirm, name="prescription-confirm"),
    path("prescriptions/<int:prescription_id>/", views.prescription_delete, name="prescription-delete"),
]
