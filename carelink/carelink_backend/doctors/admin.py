from django.contrib import admin

from .models import Appointment, Doctor, DoctorSlot


class DoctorSlotInline(admin.TabularInline):
    model = DoctorSlot
    extra = 0


@admin.register(Doctor)
class DoctorAdmin(admin.ModelAdmin):
    list_display = ('full_name', 'specialty', 'hospital', 'consultation_fee', 'rating', 'is_active')
    list_filter = ('specialty', 'is_active')
    search_fields = ('full_name', 'specialty', 'hospital')
    list_editable = ('is_active',)
    inlines = [DoctorSlotInline]


@admin.register(Appointment)
class AppointmentAdmin(admin.ModelAdmin):
    list_display = ('id', 'patient', 'doctor', 'status', 'created_at')
    list_filter = ('status', 'doctor__specialty')
    search_fields = ('patient__username', 'doctor__full_name')
    readonly_fields = ('patient', 'doctor', 'slot', 'patient_card', 'created_at')
