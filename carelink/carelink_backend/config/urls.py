from django.contrib import admin
from django.urls import path, include

from doctors.views import AppointmentCreateAPIView


urlpatterns = [
    path("admin/", admin.site.urls),

    path("api/doctors/", include("doctors.urls")),

    path(
        "api/appointments/",
        AppointmentCreateAPIView.as_view(),
        name="appointment-create"
    ),
]