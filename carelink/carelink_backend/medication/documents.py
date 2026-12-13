"""Store original validated image bytes; no public media URL or account token in a link."""
from django.db import transaction
from PIL import Image, UnidentifiedImageError
from rest_framework.exceptions import ValidationError
from .models import MedicalDocument, Prescription

MAX_BYTES = 8 * 1024 * 1024
FORMATS = {'JPEG': ('image/jpeg', 'jpg'), 'PNG': ('image/png', 'png'), 'WEBP': ('image/webp', 'webp')}


def store_image(patient, upload, *, kind=MedicalDocument.Kind.UNCLASSIFIED, prescription=None):
    if not upload or not 0 < upload.size <= MAX_BYTES:
        raise ValidationError({'file': 'Choose an image no larger than 8 MB.'})
    try:
        upload.seek(0)
        with Image.open(upload) as picture:
            if picture.format not in FORMATS or picture.width * picture.height > 20_000_000:
                raise ValidationError({'file': 'Choose a JPEG, PNG or WebP image of at most 20 megapixels.'})
            mime, ext = FORMATS[picture.format]
            picture.verify()
        upload.seek(0)
        content = upload.read(MAX_BYTES + 1)
        if not 0 < len(content) <= MAX_BYTES:
            raise ValidationError({'file': 'Choose an image no larger than 8 MB.'})
    except (UnidentifiedImageError, OSError, SyntaxError, Image.DecompressionBombError, ValueError):
        raise ValidationError({'file': 'This file is not a valid image.'}) from None
    finally:
        upload.seek(0)
    return MedicalDocument.objects.create(patient=patient, prescription=prescription, kind=kind,
        filename=f'{kind.replace("_", "-")}.{ext}', mime_type=mime, content=content, size_bytes=len(content))


@transaction.atomic
def classify_document(patient, document_id, kind):
    doc = MedicalDocument.objects.select_for_update().defer('content').filter(pk=document_id, patient=patient).first()
    if not doc or doc.prescription_id or doc.kind != MedicalDocument.Kind.UNCLASSIFIED:
        return None
    ext = doc.filename.rsplit('.', 1)[-1]
    doc.filename = f'{kind.replace("_", "-")}.{ext}'
    if kind == MedicalDocument.Kind.PRESCRIPTION:
        doc.prescription = Prescription.objects.create(patient=patient, original_filename=doc.filename,
            file_size_bytes=doc.size_bytes)
    elif kind != MedicalDocument.Kind.LAB_REPORT:
        return None
    doc.kind = kind
    doc.save(update_fields=['kind', 'prescription', 'filename'])
    return doc
