from django.contrib import admin

from .models import RequestUpdate


@admin.register(RequestUpdate)
class RequestUpdateAdmin(admin.ModelAdmin):
    list_display = ('kind', 'reference', 'patient', 'status', 'created_by', 'created_at')
    list_filter = ('kind', 'status')
    search_fields = ('patient__username', 'message')
    readonly_fields = ('created_at',)


admin.site.site_header = "CareLink Admin Portal"
admin.site.site_title = "CareLink Admin"
admin.site.index_title = "Operations Overview"
