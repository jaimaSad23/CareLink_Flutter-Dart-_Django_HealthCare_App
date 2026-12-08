"""
admin.py  ->  shows our tables in the Django admin panel (http://127.0.0.1:8000/admin/)
so we can add / edit / delete medicines using a ready-made website. No extra code needed.
"""

from django.contrib import admin

from .models import Category, Medicine

admin.site.register(Category)
admin.site.register(Medicine)

from .models import MedicineCartItem, MedicineOrder

@admin.register(MedicineOrder)
class MedicineOrderAdmin(admin.ModelAdmin):
    list_display = ('id', 'patient', 'total', 'status', 'created_at')
    list_filter = ('status',)
    readonly_fields = tuple(field.name for field in MedicineOrder._meta.fields if field.name != 'status')

    def has_add_permission(self, request):
        return False

    def has_delete_permission(self, request, obj=None):
        return False

admin.site.register(MedicineCartItem)
