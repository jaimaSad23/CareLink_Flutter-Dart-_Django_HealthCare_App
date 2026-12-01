from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.urls import include, path

from doctors.api.booking_views import AppointmentConfirmView
from .patient_views import PatientAccountView
from .notification_views import PatientNotificationsView

urlpatterns = [
    path('admin/', admin.site.urls),
    path('api/patient/notifications/', PatientNotificationsView.as_view(), name='patient-notifications'),
    path('api/patient/me/', PatientAccountView.as_view(), name='patient-account'),
    path('api/', include('medicines.urls')),
    path('api/', include('ai_assistant.urls')),
    path('api/medication/', include('medication.urls')),
    path('api/doctors/', include('doctors.urls')),
    path('api/appointments/confirm/', AppointmentConfirmView.as_view(),
         name='appointment-confirm'),
    path('api/labs/', include('labs.urls')),
]
# Development only: serve medicine images from local media/.
if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
