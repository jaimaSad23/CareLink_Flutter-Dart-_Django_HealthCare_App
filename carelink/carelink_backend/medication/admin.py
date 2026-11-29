# ==================================================
# DJANGO ADMIN
# PURPOSE: Lets us see the PostgreSQL tables in the browser at /admin/.
#          Used in the faculty demo to prove that data was saved/changed.
# ==================================================

from django.contrib import admin

from .models import CatalogueMedicine, DoseSchedule, Medicine, Prescription


class DoseScheduleInline(admin.TabularInline):
    """Shows a medicine's dose times inside the medicine page."""
    model = DoseSchedule
    extra = 0


@admin.register(Medicine)
class MedicineAdmin(admin.ModelAdmin):
    list_display = ("id", "name", "strength", "patient", "source", "verification_status", "reminder_enabled", "updated_at")
    list_filter = ("source", "verification_status", "is_active")
    search_fields = ("name", "generic_name", "extracted_name")
    inlines = [DoseScheduleInline]


@admin.register(Prescription)
class PrescriptionAdmin(admin.ModelAdmin):
    list_display = ("id", "patient", "original_filename", "status", "created_at", "analyzed_at")
    list_filter = ("status",)


@admin.register(CatalogueMedicine)
class CatalogueMedicineAdmin(admin.ModelAdmin):
    list_display = ("brand_name", "generic", "strength", "dosage_form", "manufacturer")
    search_fields = ("brand_name", "generic")
