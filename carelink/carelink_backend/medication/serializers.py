# ==================================================
# SERIALIZERS
# PURPOSE: (1) Validate data coming FROM Flutter before it touches the database.
#          (2) Convert database rows TO JSON for Flutter.
# SECTIONS: 1 Dose schedule · 2 Medicine (add/edit/list)
#           3 Saving a new medicine · 4 Prescription upload · 5 Confirm medicines
# ==================================================

import re
from datetime import timedelta, timezone as fixed_timezone
from django.utils import timezone
from django.db import transaction
from PIL import Image, UnidentifiedImageError
from rest_framework import serializers

from .models import CatalogueMedicine, DoseSchedule, Medicine, VerificationStatus


# ==================================================
# SECTION 1: Dose schedule  ({"time_of_day": "morning", "dose_time": "08:00"})
# ==================================================
class DoseScheduleSerializer(serializers.ModelSerializer):
    dose_time = serializers.TimeField(format="%H:%M", input_formats=["%H:%M"])

    class Meta:
        model = DoseSchedule
        fields = ["id", "time_of_day", "dose_time"]
        read_only_fields = ["id"]


# ==================================================
# SECTION 2: Medicine
# Used by: GET/POST /api/medication/medicines/ and PATCH /medicines/{id}/
# ==================================================
class MedicineSerializer(serializers.ModelSerializer):
    doses = DoseScheduleSerializer(many=True, required=False)
    prescription_id = serializers.IntegerField(read_only=True)
    catalogue = serializers.SerializerMethodField()

    # Write-only: sent when the patient picked a catalogue result (the catalogue's brand_id).
    # The server copies the catalogue details from its own table; the client never sends them.
    catalogue_medicine_id = serializers.IntegerField(min_value=1, required=False, allow_null=True, write_only=True)

    class Meta:
        model = Medicine
        fields = [
            "id", "name", "generic_name", "strength", "form", "purpose", "dosage_amount",
            "food_instruction", "instructions", "duration_days", "start_date", "end_date",
            "is_active", "reminder_enabled", "source", "prescription_id", "extracted_name",
            "verification_status", "catalogue", "doses", "created_at", "updated_at",
            "catalogue_medicine_id",
        ]
        # The patient can never set these directly.
        read_only_fields = [
            "id", "end_date", "source", "extracted_name", "verification_status", "created_at", "updated_at",
        ]
        extra_kwargs = {
            "duration_days": {"min_value": 1, "max_value": 365},
        }

    def get_catalogue(self, medicine):
        """The catalogue entry the patient selected, or null."""
        if not medicine.catalogue_medicine_id:
            return None
        return {
            "id": medicine.catalogue_medicine_id,
            "name": medicine.catalogue_name,
            "generic": medicine.catalogue_generic,
            "strength": medicine.catalogue_strength,
            "company": medicine.catalogue_company,
        }

    def validate_doses(self, doses):
        """1 to 6 dose times, and no time repeated."""
        if not 1 <= len(doses) <= 6:
            raise serializers.ValidationError("Add between 1 and 6 dose times.")
        times = [dose["dose_time"] for dose in doses]
        if len(times) != len(set(times)):
            raise serializers.ValidationError("The same dose time is listed twice.")
        return doses

    def validate(self, attrs):
        # A new medicine must have dose times (an edit may leave them unchanged).
        if self.instance is None and not attrs.get("doses"):
            raise serializers.ValidationError({"doses": ["At least one dose time is required."]})
        enabled = attrs.get("reminder_enabled", getattr(self.instance, "reminder_enabled", False))
        instructions = attrs.get("instructions", getattr(self.instance, "instructions", ""))
        if enabled and not re.match(r"^every\s+([1-9]|[12][0-9]|30)\s+days?\b", instructions, re.I):
            raise serializers.ValidationError({"instructions": ["Confirm the schedule frequency before enabling reminders."]})
        return self.apply_catalogue_choice(attrs)

    def apply_catalogue_choice(self, attrs):
        """
        Handles the catalogue entry the patient picked in the Add sheet.
        - On EDIT: a catalogue entry can't be set (it is only cleared by renaming).
        - On ADD: the catalogue details are read from OUR table by brand_id.
        """
        catalogue_medicine_id = attrs.pop("catalogue_medicine_id", None)
        if self.instance is not None or not catalogue_medicine_id:
            return attrs

        entry = CatalogueMedicine.objects.filter(brand_id=catalogue_medicine_id).first()
        if entry is None:
            raise serializers.ValidationError({"catalogue_medicine_id": ["Not found in the medicine catalogue."]})
        attrs.update(
            catalogue_medicine_id=entry.brand_id, catalogue_name=entry.brand_name,
            catalogue_generic=entry.generic, catalogue_strength=entry.strength,
            catalogue_company=entry.manufacturer,
        )
        return attrs

    def create(self, validated_data):
        """POST /medicines/ → INSERT medicine + its dose rows. Extra values come from serializer.save(...)."""
        return save_new_medicine(validated_data)

    @transaction.atomic
    def update(self, medicine, validated_data):
        """
        PATCH /medicines/{id}/ → UPDATE medicine.
        If "doses" is sent, the whole list is REPLACED (old rows deleted, new rows inserted).
        All inside one transaction: everything is saved, or nothing.
        """
        doses = validated_data.pop("doses", None)

        # Renamed so it no longer matches the selected catalogue entry? Then the match no longer applies.
        new_name = validated_data.get("name")
        if new_name and medicine.catalogue_name and new_name.strip().lower() != medicine.catalogue_name.strip().lower():
            medicine.clear_catalogue_match()

        for field, value in validated_data.items():
            setattr(medicine, field, value)
        medicine.calculate_end_date()
        medicine.save()

        if doses is not None:
            medicine.doses.all().delete()
            DoseSchedule.objects.bulk_create(DoseSchedule(medicine=medicine, **dose) for dose in doses)
        return medicine


# ==================================================
# SECTION 3: Saving a new medicine
# Shared by manual add (POST /medicines/) and confirm (POST /prescriptions/{id}/confirm/).
# ==================================================
@transaction.atomic
def save_new_medicine(data):
    """
    Creates one Medicine row and its DoseSchedule rows.
    `data` must contain "patient" and "doses", plus any Medicine fields.
    verification_status becomes "matched" only if a catalogue entry was selected.
    """
    data = dict(data)
    doses = data.pop("doses")
    data["verification_status"] = (
        VerificationStatus.MATCHED if data.get("catalogue_medicine_id") else VerificationStatus.NOT_VERIFIED
    )

    data.setdefault("start_date", timezone.localdate(timezone=fixed_timezone(timedelta(hours=6))))
    medicine = Medicine(**data)
    medicine.calculate_end_date()
    medicine.save()
    DoseSchedule.objects.bulk_create(DoseSchedule(medicine=medicine, **dose) for dose in doses)
    return medicine


# ==================================================
# SECTION 4: Prescription upload  (POST /prescriptions/analyze/)
# Checks the file really is a JPG/PNG image of a readable size.
# (The 5 MB limit is checked in the view first, so it can return HTTP 413.)
# ==================================================
class PrescriptionUploadSerializer(serializers.Serializer):
    image = serializers.FileField()

    ALLOWED_EXTENSIONS = ("jpg", "jpeg", "png")
    PILLOW_FORMAT_TO_MIME = {"JPEG": "image/jpeg", "PNG": "image/png"}
    MIN_SIDE_PIXELS = 300

    def validate_image(self, image):
        extension = image.name.rsplit(".", 1)[-1].lower() if "." in image.name else ""
        if extension not in self.ALLOWED_EXTENSIONS:
            raise serializers.ValidationError("Please choose a JPG or PNG image.")

        # Open with Pillow to prove it's a real image (a renamed .exe fails here).
        try:
            with Image.open(image) as picture:
                picture_format = picture.format
                width, height = picture.size
                picture.verify()
        except (UnidentifiedImageError, OSError, Image.DecompressionBombError):
            raise serializers.ValidationError("This file is not a valid image.")
        finally:
            image.seek(0)

        if picture_format not in self.PILLOW_FORMAT_TO_MIME:
            raise serializers.ValidationError("Please choose a JPG or PNG image.")
        if min(width, height) < self.MIN_SIDE_PIXELS:
            raise serializers.ValidationError("Image is too small to read. Please use a clearer photo.")

        image.detected_mime_type = self.PILLOW_FORMAT_TO_MIME[picture_format]
        return image


# ==================================================
# SECTION 5: Confirm medicines  (POST /prescriptions/{id}/confirm/)
# Same field rules as MedicineSerializer, plus "extracted_index" and "reviewed".
# ==================================================
class ConfirmedMedicineItemSerializer(MedicineSerializer):
    extracted_index = serializers.IntegerField(min_value=0)
    reviewed = serializers.BooleanField()

    class Meta(MedicineSerializer.Meta):
        fields = MedicineSerializer.Meta.fields + ["extracted_index", "reviewed"]

    def validate_reviewed(self, reviewed):
        if not reviewed:
            raise serializers.ValidationError("Each medicine must be reviewed before saving.")
        return reviewed

    def apply_catalogue_choice(self, attrs):
        """
        For confirm, only catalogue_medicine_id is taken from the request. The view
        checks it against the suggestions stored at analysis time and copies the
        catalogue details from there (the client is not trusted).
        """
        return attrs


class ConfirmMedicinesSerializer(serializers.Serializer):
    medicines = ConfirmedMedicineItemSerializer(many=True)

    def validate_medicines(self, medicines):
        if not 1 <= len(medicines) <= 20:
            raise serializers.ValidationError("Select between 1 and 20 medicines to save.")
        indexes = [medicine["extracted_index"] for medicine in medicines]
        if len(indexes) != len(set(indexes)):
            raise serializers.ValidationError("The same extracted medicine is listed twice.")
        return medicines
