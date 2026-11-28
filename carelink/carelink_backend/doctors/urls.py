
from django.urls import path

from .views import (
    DoctorListAPIView,
    DoctorDetailAPIView,
    DoctorSlotListAPIView,
)


urlpatterns = [
    path(
        "",
        DoctorListAPIView.as_view(),
        name="doctor-list"
    ),

    path(
        "<int:pk>/",
        DoctorDetailAPIView.as_view(),
        name="doctor-detail"
    ),

    path(
        "<int:pk>/slots/",
        DoctorSlotListAPIView.as_view(),
        name="doctor-slots"
    ),
]
