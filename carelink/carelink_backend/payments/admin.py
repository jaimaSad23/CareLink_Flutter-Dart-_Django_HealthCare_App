from django.contrib import admin
from .models import Payment


@admin.register(Payment)
class PaymentAdmin(admin.ModelAdmin):
    list_display = ('id', 'patient', 'source', 'source_reference', 'amount', 'method', 'status', 'created_at')
    list_filter = ('source', 'method', 'status')
    search_fields = ('source_reference', 'checkout_id', 'patient__username')
    readonly_fields = tuple(field.name for field in Payment._meta.fields)

    def has_add_permission(self, request):
        return False

    def has_delete_permission(self, request, obj=None):
        return False
