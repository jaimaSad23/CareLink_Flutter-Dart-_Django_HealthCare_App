from django.contrib import admin
from django.urls import include, path

from doctors.api.booking_views import AppointmentConfirmView

urlpatterns = [
    path('admin/', admin.site.urls),
    path('api/doctors/', include('doctors.urls')),
    path('api/appointments/confirm/', AppointmentConfirmView.as_view(),
         name='appointment-confirm'),
]