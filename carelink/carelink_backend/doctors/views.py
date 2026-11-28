"""Compatibility exports: new endpoints live in doctors.api.*."""
from .api.doctor_views import DoctorListAPIView, DoctorDetailAPIView
from .api.booking_views import DoctorWeeklySlotsView, AppointmentConfirmView
