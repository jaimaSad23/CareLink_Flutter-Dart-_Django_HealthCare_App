from pathlib import PurePath
from django import forms
from django.contrib import admin, messages
from django.db import transaction
from .models import LabTest, DiagnosticCenter, LabOffering, LabSlot, LabWeeklySlot, LabBooking, LabReport


@admin.register(LabTest)
class TestAdmin(admin.ModelAdmin):
    list_display = ('name','category','sample_type','active')
    list_filter = ('category','active')
    search_fields = ('name','code')


@admin.register(DiagnosticCenter)
class CenterAdmin(admin.ModelAdmin):
    list_display = ('name','address','is_sample','active')
    search_fields = ('name','address')
    list_filter = ('is_sample','active')


@admin.register(LabOffering)
class OfferingAdmin(admin.ModelAdmin):
    list_display = ('test','center','fee','home_collection','home_fee','active')
    list_filter = ('center','home_collection','active')
    autocomplete_fields = ('test','center')
    search_fields = ('test__name','center__name')


@admin.register(LabWeeklySlot)
class WeeklySlotAdmin(admin.ModelAdmin):
    list_display = ('offering', 'day_of_week', 'start_time', 'capacity', 'active')
    list_filter = ('offering__center', 'day_of_week', 'active')
    autocomplete_fields = ('offering',)
    search_fields = ('offering__test__name', 'offering__center__name')


@admin.register(LabSlot)
class SlotAdmin(admin.ModelAdmin):
    list_display = ('offering','starts_at','capacity','active')
    list_filter = ('offering__center','active')
    autocomplete_fields = ('offering',)
    date_hierarchy = 'starts_at'
    search_fields = ('offering__test__name','offering__center__name')
    readonly_fields = ('offering', 'starts_at')

    def has_add_permission(self, request):
        return False

    def has_delete_permission(self, request, obj=None):
        return False


@admin.register(LabBooking)
class BookingAdmin(admin.ModelAdmin):
    list_display = ('id','patient','test_name','center_name','visit_time','collection_method','fee','status')
    list_filter = ('status','collection_method','slot__offering__center')
    search_fields = ('patient__username','slot__offering__test__name','slot__offering__center__name')
    readonly_fields = ('patient','slot','collection_method','address','fee','status','created_at','batch_payment','cart_item_reference')
    actions = ('approve','decline','collect','cancel')
    list_select_related = ('patient','slot__offering__test','slot__offering__center')

    def has_add_permission(self, request): return False
    def has_delete_permission(self, request, obj=None): return False
    def test_name(self,b): return b.slot.offering.test.name
    def center_name(self,b): return b.slot.offering.center.name
    def visit_time(self,b): return b.slot.starts_at

    def transition(self, request, queryset, allowed, target):
        n = 0
        with transaction.atomic():
            for b in LabBooking.objects.select_for_update().filter(pk__in=list(queryset.values_list('pk',flat=True))).order_by('pk'):
                if b.status in allowed:
                    b.status=target
                    b.save(update_fields=['status'])
                    n += 1
        self.message_user(request,f'{n} booking(s) updated; other states skipped.',messages.SUCCESS)

    @admin.action(description='Approve pending bookings')
    def approve(self,request,queryset): self.transition(request,queryset,['pending'],'confirmed')
    @admin.action(description='Decline pending bookings')
    def decline(self,request,queryset): self.transition(request,queryset,['pending'],'declined')
    @admin.action(description='Mark confirmed samples collected')
    def collect(self,request,queryset): self.transition(request,queryset,['confirmed'],'processing')
    @admin.action(description='Cancel pending or confirmed bookings')
    def cancel(self,request,queryset): self.transition(request,queryset,['pending','confirmed'],'cancelled')


class ReportForm(forms.ModelForm):
    upload = forms.FileField(required=False,help_text='Upload the patient report as a PDF (maximum 5 MB).')

    class Meta:
        model = LabReport
        fields = ('booking','summary')

    def __init__(self,*args,**kwargs):
        super().__init__(*args,**kwargs)
        if 'booking' in self.fields:
            self.fields['booking'].queryset = LabBooking.objects.filter(status='processing',report__isnull=True)
        self.fields['upload'].required = not bool(self.instance.pk)

    def clean_upload(self):
        f = self.cleaned_data.get('upload')
        if f:
            if f.size > 5*1024*1024 or not f.name.lower().endswith('.pdf') or f.read(5)!=b'%PDF-':
                raise forms.ValidationError('Upload a PDF of at most 5 MB.')
            f.seek(0)
        return f


@admin.register(LabReport)
class ReportAdmin(admin.ModelAdmin):
    form = ReportForm
    fields = ('booking','upload','summary','filename','uploaded_at')
    readonly_fields = ('filename','uploaded_at')
    list_display = ('booking','filename','uploaded_at')
    search_fields = ('booking__patient__username','filename')
    def get_readonly_fields(self,request,obj=None):
        return self.readonly_fields + (('booking',) if obj else ())
    def get_queryset(self,request):
        return super().get_queryset(request).defer('pdf')
    def has_delete_permission(self,request,obj=None): return False

    @transaction.atomic
    def save_model(self,request,obj,form,change):
        b = LabBooking.objects.select_for_update().get(pk=obj.booking_id)
        if b.status not in ('processing','completed'):
            raise ValueError('Collect the sample before uploading a report.')
        f = form.cleaned_data.get('upload')
        if f:
            obj.pdf=f.read()
            obj.filename=PurePath(f.name).name[-150:]
        super().save_model(request,obj,form,change)
        b.status='completed'
        b.save(update_fields=['status'])
