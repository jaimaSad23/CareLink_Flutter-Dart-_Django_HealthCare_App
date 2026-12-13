from django.http import HttpResponse
from django.db import transaction
from django.shortcuts import get_object_or_404
from rest_framework.exceptions import ValidationError
from rest_framework.parsers import MultiPartParser, FormParser
from rest_framework.response import Response
from medication.models import MedicalDocument
from medication.documents import store_image, classify_document
from .profile_views import PatientProfileView


def metadata(doc):
    return {'id': doc.pk, 'filename': doc.filename, 'kind': doc.kind,
            'created_at': doc.created_at.isoformat(), 'size_bytes': doc.size_bytes}


class MedicalDocumentListView(PatientProfileView):
    parser_classes = [MultiPartParser, FormParser]

    def get(self, request):
        rows = MedicalDocument.objects.filter(patient=request.user, prescription__isnull=True).defer('content')
        return Response({'results': [metadata(doc) for doc in rows]})

    def post(self, request):
        doc = store_image(request.user, request.FILES.get('file'), kind=MedicalDocument.Kind.LAB_REPORT)
        return Response(metadata(doc), status=201)


class MedicalDocumentDetailView(PatientProfileView):
    def get(self, request, document_id):
        doc = get_object_or_404(MedicalDocument, pk=document_id, patient=request.user)
        response = HttpResponse(bytes(doc.content), content_type=doc.mime_type)
        response['Content-Disposition'] = f'inline; filename="{doc.filename}"'
        response['X-Content-Type-Options'] = 'nosniff'
        return response

    @transaction.atomic
    def delete(self, request, document_id):
        doc = get_object_or_404(MedicalDocument.objects.select_for_update().defer('content'), pk=document_id,
                                patient=request.user, prescription__isnull=True)
        doc.delete()
        return Response(status=204)

    def patch(self, request, document_id):
        kind = request.data.get('kind')
        if kind not in (MedicalDocument.Kind.PRESCRIPTION, MedicalDocument.Kind.LAB_REPORT):
            raise ValidationError({'kind': 'Choose prescription or lab_report.'})
        get_object_or_404(MedicalDocument.objects.defer('content'), pk=document_id, patient=request.user,
                          prescription__isnull=True, kind=MedicalDocument.Kind.UNCLASSIFIED)
        doc = classify_document(request.user, document_id, kind)
        if doc is None:
            raise ValidationError({'kind': 'This document has already been classified or deleted.'})
        return Response(metadata(doc))
