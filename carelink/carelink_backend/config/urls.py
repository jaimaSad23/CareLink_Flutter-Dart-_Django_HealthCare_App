from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.urls import include, path

from doctors.api.booking_views import AppointmentConfirmView
from .patient_views import PatientAccountView
from .notification_views import PatientNotificationsView
from patients import auth_views, profile_views
from portal.views import AdminPortalView
from . import admin_api

urlpatterns = [
    path('admin/', admin.site.urls),
    path('api/auth/register/', auth_views.RegisterView.as_view()),
    # The Flutter login screen uses one endpoint; the role comes from the Django account.
    path('api/auth/login/', auth_views.LoginView.as_view()),
    path('api/auth/patient/login/', auth_views.PatientLoginView.as_view()),
    path('api/auth/admin/login/', auth_views.AdminLoginView.as_view()),
    path('api/auth/me/', auth_views.SessionView.as_view()),
    path('api/auth/logout/', auth_views.LogoutView.as_view()),
    path('api/auth/recover/', auth_views.RecoverView.as_view()),
    path('api/admin/overview/', auth_views.AdminOverviewView.as_view()),
    path('api/admin/dashboard/', admin_api.AdminDashboardView.as_view()),
    path('api/admin/appointments/', admin_api.AdminAppointmentsView.as_view()),
    path('api/admin/appointments/<int:pk>/', admin_api.AdminAppointmentDetailView.as_view()),
    path('api/admin/lab-bookings/', admin_api.AdminLabBookingsView.as_view()),
    path('api/admin/lab-bookings/<int:pk>/', admin_api.AdminLabBookingDetailView.as_view()),
    path('api/admin/medicine-orders/', admin_api.AdminOrdersView.as_view()),
    path('api/admin/medicine-orders/<int:pk>/', admin_api.AdminOrderDetailView.as_view()),
    path('api/admin/doctors/', admin_api.AdminDoctorsView.as_view()),
    path('api/admin/doctors/<int:pk>/', admin_api.AdminDoctorDetailView.as_view()),
    path('api/admin/medicines/', admin_api.AdminMedicinesView.as_view()),
    path('api/admin/medicines/<int:pk>/', admin_api.AdminMedicineDetailView.as_view()),
    path('api/admin/patients/', admin_api.AdminPatientsView.as_view()),
    path('api/admin/lab-bookings/<int:pk>/report/', admin_api.AdminLabReportView.as_view()),
    path('api/admin/prescriptions/', admin_api.AdminPrescriptionsView.as_view()),
    path('api/admin/prescriptions/<int:pk>/', admin_api.AdminPrescriptionDetailView.as_view()),
    path('api/admin/doctors/<int:pk>/slots/', admin_api.AdminDoctorSlotsView.as_view()),
    path('api/admin/doctor-slots/<int:pk>/', admin_api.AdminDoctorSlotDetailView.as_view()),
    # Web admin portal: review requests and send results back to the patient app.
    path('portal/', AdminPortalView.as_view(), name='admin-portal'),
    # Patient profile hub (used by the Flutter profile pages).
    path('api/patient/profile/photo/', profile_views.ProfilePhotoView.as_view()),
    path('api/patient/profile/family/', profile_views.FamilyView.as_view()),
    path('api/patient/profile/family/<int:member_id>/', profile_views.FamilyDetailView.as_view()),
    path('api/patient/profile/family/<int:member_id>/switch/', profile_views.FamilySwitchView.as_view()),
    path('api/patient/profile/family/return/', profile_views.FamilyReturnView.as_view()),
    path('api/patient/profile/appointments/', profile_views.AppointmentHistoryView.as_view()),
    path('api/patient/profile/prescriptions/', profile_views.PrescriptionHistoryView.as_view()),
    path('api/patient/profile/password/', profile_views.PasswordChangeView.as_view()),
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
    urlpatterns += static(settings.MEDIA_URL + 'medicine/', document_root=settings.MEDIA_ROOT / 'medicine')
