from django.urls import path
from .api.doctor_views import DoctorDetailAPIView, DoctorListAPIView
from .api.booking_views import DoctorWeeklySlotsView

urlpatterns = [
    path('', DoctorListAPIView.as_view(), name='doctor-list'),
    path('<int:doctor_id>/slots/', DoctorWeeklySlotsView.as_view(),
         name='doctor-weekly-slots'),
    path('<int:pk>/', DoctorDetailAPIView.as_view(), name='doctor-detail'),
]
