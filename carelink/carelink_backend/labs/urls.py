from django.urls import path
from .views import CatalogueView, OfferingsView, SlotsView, BookingView, ReportView, ReportDownloadView

urlpatterns = [
    path('catalogue/',CatalogueView.as_view()),
    path('tests/<int:test_id>/offerings/',OfferingsView.as_view()),
    path('offerings/<int:offering_id>/slots/',SlotsView.as_view()),
    path('bookings/',BookingView.as_view()),
    path('bookings/<int:booking_id>/report/',ReportView.as_view()),
    path('bookings/<int:booking_id>/report/download/',ReportDownloadView.as_view()),
]
