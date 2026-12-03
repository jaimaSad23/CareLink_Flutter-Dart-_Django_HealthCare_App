from django.urls import path
from .views import CatalogueView, OfferingsView, SlotsView, BookingView, ReportView, ReportDownloadView, ReportDownloadTicketView

from .cart_views import LabCartView, LabCartItemView, LabCartCheckoutView

urlpatterns = [
    path('cart/', LabCartView.as_view()),
    path('cart/<int:item_id>/', LabCartItemView.as_view()),
    path('cart/checkout/', LabCartCheckoutView.as_view()),
    path('catalogue/',CatalogueView.as_view()),
    path('tests/<int:test_id>/offerings/',OfferingsView.as_view()),
    path('offerings/<int:offering_id>/slots/',SlotsView.as_view()),
    path('bookings/',BookingView.as_view()),
    path('bookings/<int:booking_id>/report/',ReportView.as_view()),
    path('bookings/<int:booking_id>/report/ticket/',ReportDownloadTicketView.as_view()),
    path('bookings/<int:booking_id>/report/download/',ReportDownloadView.as_view()),
]
