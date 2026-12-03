from django.contrib import admin
from .models import PatientHealthProfile
from django import forms


class PatientHealthProfileForm(forms.ModelForm):
    class Meta:
        model = PatientHealthProfile
        exclude = ('recovery_digest',)

    def clean_date_of_birth(self):
        from django.utils import timezone
        value = self.cleaned_data.get('date_of_birth')
        if value is not None and value > timezone.localdate():
            raise forms.ValidationError('Date of birth cannot be in the future.')
        return value


@admin.register(PatientHealthProfile)
class PatientHealthProfileAdmin(admin.ModelAdmin):
    form = PatientHealthProfileForm
    list_display = ('patient', 'date_of_birth', 'height_cm', 'weight_kg', 'updated_at')
    search_fields = ('patient__username',)
