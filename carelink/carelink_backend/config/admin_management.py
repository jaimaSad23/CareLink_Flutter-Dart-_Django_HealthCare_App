"""Explicit, permission-checked catalogue CRUD shared by both custom admin UIs."""
from django.contrib.auth import get_user_model
from django.core.exceptions import ValidationError as ModelError
from django.db import IntegrityError, transaction
from django.db.models import Q
from django.db.models.deletion import ProtectedError, RestrictedError
from django.conf import settings
from pathlib import Path
from rest_framework import serializers
from rest_framework.exceptions import NotFound, PermissionDenied, ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from patients.authentication import AdminAuthentication
from patients.auth_views import PrivateView
from patients.models import AccountSession, FamilyMember
from doctors.models import Doctor, DoctorSlot, Appointment
from medicines.models import Category, Medicine
from medicines.cart_models import MedicineOrder
from labs.models import LabTest, DiagnosticCenter, LabOffering, LabWeeklySlot, LabBooking
from payments.models import Payment
from ai_assistant.models import ChatSession, ChatMessage
from medication.models import MedicalDocument
from config.fast_cache import bump_catalogue
from .admin_api import can

User = get_user_model()
# Explicit allowlist: never expose credentials, staff flags, or arbitrary models.
RESOURCES = {
    'doctors': (Doctor, 'Doctors', ('full_name','specialty','qualifications','hospital','experience_years','consultation_fee','about','photo_url','is_active','rating','rating_count'), ('full_name','specialty','hospital')),
    'doctor-slots': (DoctorSlot, 'Doctor weekly slots', ('doctor','day_of_week','start_time','end_time','consultation_type'), ('doctor__full_name','day_of_week')),
    'medicine-categories': (Category, 'Medicine categories', ('name','icon'), ('name',)),
    'medicines': (Medicine, 'Medicines', ('name','generic_name','category','price','image','in_stock','dosage_form','manufacturer','used_for','requires_prescription','overview','usage_safety','delivery_info'), ('name','generic_name','manufacturer')),
    'lab-tests': (LabTest, 'Lab tests', ('code','name','category','sample_type','description','preparation','report_hours','active'), ('name','code','category')),
    'diagnostic-centers': (DiagnosticCenter, 'Diagnostic centers', ('code','name','address','license_number','contact','email','operating_hours','active','is_sample'), ('name','code','address')),
    'lab-offerings': (LabOffering, 'Lab center prices', ('test','center','fee','home_collection','home_fee','active'), ('test__name','center__name')),
    'lab-weekly-slots': (LabWeeklySlot, 'Lab weekly slots', ('offering','day_of_week','start_time','capacity','active'), ('offering__test__name','offering__center__name')),
    'patients': (User, 'Patients', ('username','first_name','last_name','email','is_active'), ('username','first_name','last_name','email')),
    'patient-documents': (MedicalDocument, 'Patient uploaded documents', (), ('patient__username','filename','kind')),
}


def photos():
    root = Path(settings.MEDIA_ROOT) / 'medicine'
    return sorted('medicine/' + p.name for p in root.glob('*') if p.is_file() and not p.is_symlink() and p.suffix.lower() in {'.png','.jpg','.jpeg','.webp'})


def serializer_for(key):
    model, _, fields, _ = RESOURCES[key]
    class Editor(serializers.ModelSerializer):
        class Meta:
            pass
    Editor.Meta.model = model
    Editor.Meta.fields = fields
    if key == 'medicines':
        Editor._declared_fields['image'] = serializers.ChoiceField(choices=photos(), required=False, allow_blank=True)
    return Editor


def queryset(key):
    model = RESOURCES[key][0]
    rows = model.objects.all()
    if key == 'patients':
        rows = rows.filter(is_staff=False, is_superuser=False)
    if key == 'patient-documents':
        rows = rows.defer('content').select_related('patient')
    if key in ('doctor-slots','lab-offerings','lab-weekly-slots'):
        rows = rows.select_related(*({'doctor-slots': ['doctor'], 'lab-offerings': ['test','center'], 'lab-weekly-slots': ['offering__test','offering__center']}[key]))
    return rows.order_by('-pk')


def permissions(user, key):
    model = RESOURCES[key][0]
    # Patient account edits and deletions are superuser-only, to avoid exposing
    # authentication administration to catalogue staff.
    patient_admin = key not in ('patients','patient-documents') or user.is_superuser
    return {action: bool(patient_admin and can(user, model, action) and
                        not (key == 'patient-documents' and action in ('add','change')) and
                        not (key == 'patients' and action == 'add'))
            for action in ('view','add','change','delete')}


def require(user, key, action):
    if key not in RESOURCES:
        raise NotFound('Unknown management section.')
    if not permissions(user, key)[action]:
        raise PermissionDenied('Your administrator account does not have permission for this action.')


def representation(key, obj):
    if key == 'patient-documents':
        values = {'patient': obj.patient.get_username(), 'filename': obj.filename,
                  'kind': obj.kind, 'created_at': obj.created_at.isoformat()}
        return {'id': obj.pk, 'label': obj.filename, 'values': values}
    values = dict(serializer_for(key)(obj).data)
    if key == 'patients':
        label = obj.get_full_name() or obj.get_username()
    elif key == 'lab-weekly-slots':
        label = f'{obj.offering} — {obj.get_day_of_week_display()} {obj.start_time:%H:%M}'
    else:
        label = str(obj)
    if key == 'medicines':
        values['image'] = obj.image.name if obj.image else ''
    return {'id': obj.pk, 'label': label, 'values': values}


def form_schema(key):
    if key == 'patient-documents':
        return []
    model, _, names, _ = RESOURCES[key]
    fields = serializer_for(key)().fields
    result = []
    for name in names:
        f = fields[name]
        mf = model._meta.get_field(name)
        default = mf.get_default() if mf.has_default() else None
        choices = []
        kind = 'text'
        if isinstance(f, serializers.PrimaryKeyRelatedField):
            kind = 'choice'
            choices = [{'value': str(o.pk), 'label': str(o)} for o in f.queryset.order_by('pk')]
        elif isinstance(f, serializers.ChoiceField):
            kind = 'choice'
            choices = [{'value': str(v), 'label': str(label)} for v,label in f.choices.items()]
        elif isinstance(f, serializers.BooleanField):
            kind = 'bool'
        elif isinstance(f, (serializers.IntegerField, serializers.DecimalField, serializers.FloatField)):
            kind = 'number'
        elif isinstance(f, serializers.TimeField):
            kind = 'time'
        elif mf.get_internal_type() == 'TextField':
            kind = 'multiline'
        if name == 'image':
            kind = 'choice'
            choices = [{'value': p, 'label': p.split('/')[-1]} for p in photos()]
        result.append({'name': name, 'label': name.replace('_',' ').capitalize(), 'kind': kind,
                       'required': f.required, 'nullable': f.allow_null, 'blank': getattr(f,'allow_blank',False),
                       'default': default, 'choices': choices,
                       'help': str(mf.help_text or '') if name != 'image' else 'Optional: select an existing product image. New image files must be deployed in media/medicine.'})
    return result


def save(key, data, obj=None):
    if not isinstance(data, dict):
        # DRF JSON objects are dictionaries; do not silently accept arrays.
        raise ValidationError('Send an object with field values.')
    allowed = RESOURCES[key][2]
    if set(data) - set(allowed):
        raise ValidationError('Unknown or read-only field.')
    if not data:
        raise ValidationError('Enter at least one field.')
    if key == 'patients' and obj is None:
        raise PermissionDenied('Patients register through CareLink.')
    editor = serializer_for(key)(obj, data=data, partial=obj is not None)
    editor.is_valid(raise_exception=True)
    values = editor.validated_data
    model = RESOURCES[key][0]
    candidate = obj or model()
    # Schedules already used by appointments must retain their original identity.
    immutable = {'doctor-slots': ('doctor','day_of_week','start_time','end_time','consultation_type'),
                 'lab-offerings': ('test','center'),
                 'lab-weekly-slots': ('offering','day_of_week','start_time')}.get(key, ())
    if obj and any(name in values and values[name] != getattr(obj,name) for name in immutable):
        if key == 'doctor-slots' and obj.appointments.exists() or key == 'lab-offerings' and obj.slots.exists() or key == 'lab-weekly-slots' and obj.offering.slots.exists():
            raise ValidationError({'detail':'This schedule or offering has history. Create a new one; disable the old one where available.'})
    for name,value in values.items():
        setattr(candidate,name,value)
    if key == 'doctors' and (candidate.consultation_fee < 0 or candidate.rating is not None and not 0 <= candidate.rating <= 5):
        raise ValidationError({'detail':'Fee must be nonnegative and rating must be between 0 and 5.'})
    if key == 'medicines' and candidate.price < 0:
        raise ValidationError({'price':'Price must be nonnegative.'})
    if key == 'doctor-slots' and candidate.end_time and candidate.end_time <= candidate.start_time:
        raise ValidationError({'end_time':'End time must be after start time.'})
    try:
        candidate.full_clean(exclude=['password'] if key == 'patients' else [])
        candidate.save()
    except ModelError as exc:
        raise ValidationError(exc.message_dict if hasattr(exc,'message_dict') else exc.messages) from None
    if key == 'patients' and not candidate.is_active:
        AccountSession.objects.filter(user=candidate).delete()
    transaction.on_commit(bump_catalogue)
    return candidate


def remove(key, row):
    if key == 'patients':
        if FamilyMember.objects.filter(Q(owner=row)|Q(patient=row)).exists():
            raise ValidationError({'detail':'This patient has a family profile relationship. Deactivate the account instead, or resolve the family links first.'})
        if (Appointment.objects.filter(patient=row).exists() or LabBooking.objects.filter(patient=row).exists()
                or MedicineOrder.objects.filter(patient=row).exists() or Payment.objects.filter(patient=row).exists()):
            raise ValidationError({'detail':'This patient has booking, order or payment history. Deactivate instead to preserve records.'})
        # Explicit patient deletion includes owned AI history, which otherwise
        # uses PROTECT. Other patient-owned records use database cascades.
        ChatMessage.objects.filter(user=row).delete()
        ChatSession.objects.filter(user=row).delete()
    if key == 'medicine-categories' and row.medicines.exists():
        raise ValidationError({'detail':'Move or delete the medicines in this category before deleting it.'})
    if key == 'medicines' and row.medicinecartitem_set.exists():
        raise ValidationError({'detail':'This medicine is in a patient cart. Mark it out of stock instead.'})
    if key == 'doctor-slots' and row.appointments.exists():
        raise ValidationError({'detail':'This slot has appointment history and cannot be deleted.'})
    try:
        row.delete()
    except (ProtectedError, RestrictedError):
        raise ValidationError({'detail':'This record is linked to existing data. Disable it or remove unused dependent records first.'}) from None
    transaction.on_commit(bump_catalogue)


class ManagementView(PrivateView):
    authentication_classes = [AdminAuthentication]
    permission_classes = [IsAuthenticated]


class ManagementIndex(ManagementView):
    def get(self, request):
        return Response({'resources':[{'key':key,'label':spec[1], 'permissions':permissions(request.user,key)}
                     for key,spec in RESOURCES.items() if permissions(request.user,key)['view']]})


class ManagementList(ManagementView):
    def get(self, request, resource):
        require(request.user,resource,'view')
        rows = queryset(resource)
        q = request.query_params.get('q','').strip()[:200]
        if q:
            predicate = Q()
            for field in RESOURCES[resource][3]:
                predicate |= Q(**{field+'__icontains':q})
            rows = rows.filter(predicate)
        try:
            page = max(1, int(request.query_params.get('page',1)))
        except ValueError:
            raise ValidationError('Invalid page.') from None
        total = rows.count()
        return Response({'results':[representation(resource,r) for r in rows[(page-1)*40:page*40]],
                         'count':total, 'page':page, 'page_size':40, 'permissions':permissions(request.user,resource)})

    def post(self, request, resource):
        require(request.user,resource,'add')
        try:
            with transaction.atomic():
                obj = save(resource,request.data)
                return Response(representation(resource,obj),status=201)
        except IntegrityError:
            raise ValidationError({'detail':'Duplicate or conflicting record. Check the fields.'}) from None


class ManagementSchema(ManagementView):
    def get(self, request, resource):
        require(request.user,resource,'view')
        p = permissions(request.user,resource)
        if not (p['add'] or p['change']):
            raise PermissionDenied('No editing permission.')
        return Response({'fields':form_schema(resource)})


class ManagementDetail(ManagementView):
    def patch(self, request, resource, pk):
        require(request.user,resource,'change')
        try:
            with transaction.atomic():
                row = queryset(resource).select_for_update(of=('self',)).filter(pk=pk).first()
                if row is None: raise NotFound('Record not found.')
                return Response(representation(resource,save(resource,request.data,row)))
        except IntegrityError:
            raise ValidationError({'detail':'Duplicate or conflicting record. Check the fields.'}) from None

    def delete(self, request, resource, pk):
        require(request.user,resource,'delete')
        if request.query_params.get('confirm') != str(pk):
            raise ValidationError({'detail':'Explicit deletion confirmation is required.'})
        try:
            with transaction.atomic():
                row = queryset(resource).select_for_update(of=('self',)).filter(pk=pk).first()
                if row is None: raise NotFound('Record not found.')
                remove(resource,row)
        except IntegrityError:
            raise ValidationError({'detail':'This record is linked to existing data and cannot be deleted.'}) from None
        return Response(status=204)
