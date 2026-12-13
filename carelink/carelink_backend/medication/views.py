# ==================================================
# API VIEWS (endpoint handlers)
# PURPOSE: Each function below handles one URL. It checks the request,
#          calls serializers / services / the database, and returns JSON.
#          Every endpoint uses the authenticated patient assigned server-side,
#          and every query is limited to request.user's own records.
#
#   Page 1 (Your Medication)
#     medicine_list_create   GET/POST  /api/medication/medicines/
#     medicine_detail        PATCH/DELETE /api/medication/medicines/{id}/
#     catalogue_search       GET       /api/medication/catalogue/search/?q=
#   Page 2 (Upload Prescription)
#     prescription_analyze   POST      /api/medication/prescriptions/analyze/
#     prescription_confirm   POST      /api/medication/prescriptions/{id}/confirm/
#     prescription_delete    DELETE    /api/medication/prescriptions/{id}/
# ==================================================

import logging

from django.conf import settings
from django.db import transaction
from django.db.models import Q
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import status
from rest_framework.decorators import api_view, throttle_classes, authentication_classes, permission_classes
from rest_framework.permissions import IsAuthenticated
from patients.authentication import PatientAuthentication
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from rest_framework.throttling import UserRateThrottle

from .models import Medicine, Prescription, VerificationStatus, MedicalDocument
from .documents import store_image
from .serializers import (
    ConfirmMedicinesSerializer,
    MedicineSerializer,
    PrescriptionUploadSerializer,
    save_new_medicine,
)
from .services import gemini_service, verification_service

logger = logging.getLogger(__name__)


# ==================================================
# Helpers
# ==================================================
class PrescriptionAnalyzeThrottle(UserRateThrottle):
    scope = "prescription_analyze"
    rate = "10/hour"  # per authenticated patient


def error_response(detail, code, http_status):
    """Same error shape as DRF: {"detail": "...", "code": "..."}."""
    return Response({"detail": detail, "code": code}, status=http_status)


# ==================================================
# MY MEDICINES: LIST / SEARCH / ADD
# ENDPOINT: GET, POST /api/medication/medicines/
# CALLED BY: Flutter MedicineApiService.fetchMedicines / createMedicine (page 1)
# TALKS TO: PostgreSQL (medication_medicine, medication_doseschedule)
# ==================================================
@api_view(["GET", "POST"])
@authentication_classes([PatientAuthentication])
@permission_classes([IsAuthenticated])
def medicine_list_create(request):
    if request.method == "POST":
        # SECTION 1: Validate the new medicine (MedicineSerializer rules)
        serializer = MedicineSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        # SECTION 2: INSERT, with the patient assigned by the server (never from the body)
        medicine = serializer.save(patient=request.user, source=Medicine.Source.MANUAL)
        return Response(MedicineSerializer(medicine).data, status=status.HTTP_201_CREATED)

    # SECTION 1: Read and check query parameters
    search = request.query_params.get("search", "").strip()
    active = request.query_params.get("active")
    if len(search) > 100:
        raise ValidationError({"search": ["Search text can be at most 100 characters."]})
    if active not in (None, "true", "false"):
        raise ValidationError({"active": ["Use true or false."]})

    # SECTION 2: SELECT only this patient's medicines (+ their doses in one extra query)
    medicines = Medicine.objects.filter(patient=request.user).prefetch_related("doses")
    if search:
        medicines = medicines.filter(Q(name__icontains=search) | Q(generic_name__icontains=search))
    if active is not None:
        medicines = medicines.filter(is_active=(active == "true"))

    # SECTION 3: Return JSON
    results = MedicineSerializer(medicines, many=True).data
    return Response({"count": len(results), "results": results})


# ==================================================
# MY MEDICINES: EDIT / DELETE ONE
# ENDPOINT: PATCH, DELETE /api/medication/medicines/{id}/
# CALLED BY: Flutter MedicineApiService.updateMedicine / deleteMedicine (page 1)
# TALKS TO: PostgreSQL (UPDATE / DELETE)
# ==================================================
@api_view(["PATCH", "DELETE"])
@authentication_classes([PatientAuthentication])
@permission_classes([IsAuthenticated])
def medicine_detail(request, medicine_id):
    # SECTION 1: Load the medicine. Someone else's ID gives 404 (not 403), so IDs can't be probed.
    medicine = get_object_or_404(Medicine, id=medicine_id, patient=request.user)

    if request.method == "DELETE":
        # SECTION 2a: DELETE (dose rows are removed automatically by ON DELETE CASCADE)
        medicine.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)

    # SECTION 2b: Validate only the fields sent (partial=True), then UPDATE
    serializer = MedicineSerializer(medicine, data=request.data, partial=True)
    serializer.is_valid(raise_exception=True)
    medicine = serializer.save()
    return Response(MedicineSerializer(medicine).data)


# ==================================================
# CATALOGUE SEARCH (for the Add sheet)
# ENDPOINT: GET /api/medication/catalogue/search/?q=napa
# CALLED BY: Flutter MedicineApiService.searchCatalogue (page 1)
# TALKS TO: PostgreSQL medication_cataloguemedicine (the Bangladesh medicine list)
# ==================================================
@api_view(["GET"])
@authentication_classes([PatientAuthentication])
@permission_classes([IsAuthenticated])
def catalogue_search(request):
    # SECTION 1: Validate the search text
    query = request.query_params.get("q", "").strip()
    if not 2 <= len(query) <= 100:
        raise ValidationError({"q": ["Enter 2 to 100 characters."]})

    # SECTION 2: Search the catalogue (close spellings + names containing the text)
    clean_query = verification_service.normalize_medicine_name(query) or query.lower()
    try:
        results = verification_service.search_catalogue(clean_query)
    except verification_service.CatalogueUnavailableError:
        return error_response(
            "Medicine catalogue is currently unavailable. You can still add the medicine manually.",
            "catalogue_unavailable",
            status.HTTP_503_SERVICE_UNAVAILABLE,
        )

    # SECTION 3: Best matches first, at most 20, without the internal score
    ranked = verification_service.rank_by_similarity(clean_query, results)[:20]
    for result in ranked:
        result.pop("similarity")
    return Response({"results": ranked})


# ==================================================
# PRESCRIPTION ANALYSIS
# ENDPOINT: POST /api/medication/prescriptions/analyze/   (multipart, field "image")
# PURPOSE: Receives an uploaded prescription and requests
#          medicine information from the Gemini API.
# CALLED BY: Flutter PrescriptionApiService.analyzePrescription (page 2)
# TALKS TO: PostgreSQL (Prescription, CatalogueMedicine), Gemini
# NOTE: Creates NO Medicine rows. The result is a draft for the patient to review.
# ==================================================
@api_view(["POST"])
@authentication_classes([PatientAuthentication])
@permission_classes([IsAuthenticated])
@throttle_classes([PrescriptionAnalyzeThrottle])
def prescription_analyze(request):
    # SECTION 1: Validate uploaded image
    uploaded_image = request.FILES.get("image")
    if uploaded_image is not None and uploaded_image.size > settings.PRESCRIPTION_MAX_UPLOAD_BYTES:
        return error_response(
            "Image is larger than 5 MB. Please choose a smaller image.",
            "file_too_large",
            status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
        )
    serializer = PrescriptionUploadSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    image = serializer.validated_data["image"]
    image_bytes = image.read()
    image.seek(0)

    # SECTION 2: Save prescription record (status = uploaded)
    with transaction.atomic():
        prescription = Prescription.objects.create(
            patient=request.user,
            original_filename="prescription." + ("png" if image.detected_mime_type == "image/png" else "jpg"),
            file_size_bytes=image.size,
        )
        store_image(request.user, image, kind=MedicalDocument.Kind.PRESCRIPTION, prescription=prescription)

    # SECTION 3: Send image to Gemini
    try:
        extraction = gemini_service.extract_prescription_data(image_bytes, image.detected_mime_type)
    except gemini_service.GeminiUnavailableError:
        mark_analysis_failed(prescription, "Analysis service unavailable.")
        return error_response(
            "Prescription saved in My Prescriptions. Analysis service is busy; try again later.",
            "analysis_unavailable",
            status.HTTP_503_SERVICE_UNAVAILABLE,
        )
    except gemini_service.GeminiInvalidResponseError:
        mark_analysis_failed(prescription, "Analysis returned unusable data.")
        return error_response(
            "Original saved in My Prescriptions. We couldn't read this image; try a clearer photo.",
            "analysis_invalid",
            status.HTTP_502_BAD_GATEWAY,
        )

    # SECTION 4: Verify medicine names against the Bangladesh medicine catalogue
    medicines = []
    for index, extracted in enumerate(extraction["medicines"]):
        verification = verification_service.verify_medicine_name(
            extracted["name"], extracted["strength"], extracted["form"]
        )
        medicines.append({
            "index": index,
            "extracted": extracted,
            "verification": verification,
            "needs_review": needs_review(extracted, verification),
        })

    # SECTION 5: Store the draft and return the analysis result
    warnings = extraction["warnings"] + [
        "AI extraction can be wrong. A catalogue name match does not verify dose, strength or suitability. Confirm details with a clinician or pharmacist before saving."
    ]
    prescription.extracted_data = {
        "is_prescription": extraction["is_prescription"],
        "vitals": extraction["vitals"],
        "medicines": medicines,
        "warnings": warnings,
    }
    prescription.status = Prescription.Status.ANALYZED
    prescription.analyzed_at = timezone.now()
    prescription.save()

    return Response({
        "prescription_id": prescription.id,
        "status": prescription.status,
        "original_filename": prescription.original_filename,
        "file_size_bytes": prescription.file_size_bytes,
        **prescription.extracted_data,
    })


def needs_review(extracted, verification):
    """
    True if the patient MUST look at this medicine before it can be saved:
    not an exact catalogue match, something unclear, or key information missing.
    """
    return True  # Every extracted medicine requires explicit review.


def mark_analysis_failed(prescription, message):
    """Records the failure; the private original remains available in My Prescriptions."""
    if prescription.image:
        prescription.image.delete(save=False)
    prescription.status = Prescription.Status.ANALYSIS_FAILED
    prescription.error_message = message
    prescription.save()
    logger.info("Prescription %s analysis failed", prescription.id)


# ==================================================
# CONFIRM & SAVE MEDICINES
# ENDPOINT: POST /api/medication/prescriptions/{id}/confirm/
# PURPOSE: The ONLY way AI-extracted data becomes Medicine records.
# CALLED BY: Flutter PrescriptionApiService.confirmMedicines (page 2, "Save to my Medication")
# TALKS TO: PostgreSQL (INSERT Medicine + DoseSchedule, UPDATE Prescription)
# ==================================================
@api_view(["POST"])
@authentication_classes([PatientAuthentication])
@permission_classes([IsAuthenticated])
@transaction.atomic
def prescription_confirm(request, prescription_id):
    # SECTION 1: Load prescription (must be this patient's, and analysed but not yet saved)
    prescription = get_object_or_404(Prescription.objects.select_for_update(), id=prescription_id, patient=request.user)
    if prescription.status == Prescription.Status.SAVED:
        return error_response("These medicines were already saved.", "already_saved", status.HTTP_409_CONFLICT)
    if prescription.status != Prescription.Status.ANALYZED:
        return error_response("This prescription has not been analysed.", "not_analyzed", status.HTTP_409_CONFLICT)

    # SECTION 2: Validate the reviewed medicines
    serializer = ConfirmMedicinesSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    if not prescription.extracted_data.get("is_prescription"):
        raise ValidationError({"medicines": ["This image was not recognized as a prescription."]})
    stored_medicines = prescription.extracted_data["medicines"]

    # SECTION 3: Build each medicine from the request + the SERVER's stored analysis
    medicines_to_save = []
    for item in serializer.validated_data["medicines"]:
        index = item.pop("extracted_index")
        item.pop("reviewed")
        if index >= len(stored_medicines):
            raise ValidationError({"medicines": [f"extracted_index {index} does not exist."]})
        stored = stored_medicines[index]

        # The original AI reading comes from our copy, not from the client.
        item["extracted_name"] = stored["extracted"]["name"] or ""

        # A catalogue choice must be one of the suggestions we stored for this medicine.
        if item.get("catalogue_medicine_id"):
            suggestion = find_stored_suggestion(stored, item["catalogue_medicine_id"])
            if suggestion is None:
                raise ValidationError({"medicines": [f"Catalogue choice for medicine {index} is not one of its suggestions."]})
            item.update(
                catalogue_name=suggestion["name"], catalogue_generic=suggestion["generic"],
                catalogue_strength=suggestion["strength"], catalogue_company=suggestion["company"],
            )
        medicines_to_save.append(item)

    # SECTION 4: INSERT all medicines in ONE transaction (all saved, or none)
    with transaction.atomic():
        saved = [
            save_new_medicine({
                **item,
                "patient": request.user,
                "prescription": prescription,
                "source": Medicine.Source.PRESCRIPTION,
            })
            for item in medicines_to_save
        ]
        prescription.status = Prescription.Status.SAVED
        prescription.save()

    # SECTION 5: Return the saved medicines
    return Response(
        {
            "prescription_id": prescription.id,
            "status": prescription.status,
            "saved_medicines": MedicineSerializer(saved, many=True).data,
        },
        status=status.HTTP_201_CREATED,
    )


def find_stored_suggestion(stored_medicine, catalogue_medicine_id):
    """Returns the stored suggestion with this catalogue id, or None."""
    for suggestion in stored_medicine["verification"]["suggestions"]:
        if suggestion["catalogue_medicine_id"] == catalogue_medicine_id:
            return suggestion
    return None


# ==================================================
# DELETE PRESCRIPTION
# ENDPOINT: DELETE /api/medication/prescriptions/{id}/
# CALLED BY: Flutter PrescriptionApiService.deletePrescription (page 2, bin icon)
# TALKS TO: PostgreSQL (private original cascades); legacy image file if present. Saved medicines stay (prescription_id → NULL).
# ==================================================
@api_view(["DELETE"])
@authentication_classes([PatientAuthentication])
@permission_classes([IsAuthenticated])
def prescription_delete(request, prescription_id):
    prescription = get_object_or_404(Prescription, id=prescription_id, patient=request.user)
    if prescription.image:
        prescription.image.delete(save=False)
    prescription.delete()
    return Response(status=status.HTTP_204_NO_CONTENT)
