# ==================================================
# DATABASE MODELS: Medication feature
# PURPOSE: Each class below is one PostgreSQL table. Django migrations
#          create the tables from these classes (no hand-written SQL).
#
#   Model              PostgreSQL table                 Stores
#   Prescription   →   medication_prescription          uploaded image + Gemini's draft
#   Medicine       →   medication_medicine              patient-confirmed medicines
#   DoseSchedule   →   medication_doseschedule          dose times of a medicine
#   CatalogueMedicine→ medication_cataloguemedicine     local Bangladesh medicine list
#
# See docs/database_design.md for field-by-field explanations.
# ==================================================

import uuid
from datetime import timedelta

from django.conf import settings
from django.db import models
from django.utils import timezone


# ==================================================
# SECTION 1: Shared choices
# The same allowed values are used by models, serializers and the
# Gemini cleaning code, so they are defined once here.
# ==================================================
class MedicineForm(models.TextChoices):
    TABLET = "tablet", "Tablet"
    CAPSULE = "capsule", "Capsule"
    SYRUP = "syrup", "Syrup"
    INJECTION = "injection", "Injection"
    DROPS = "drops", "Drops"
    CREAM = "cream", "Cream"
    INHALER = "inhaler", "Inhaler"
    OTHER = "other", "Other"


class FoodInstruction(models.TextChoices):
    BEFORE_FOOD = "before_food", "Before food"
    AFTER_FOOD = "after_food", "After food"
    WITH_FOOD = "with_food", "With food"
    NOT_SPECIFIED = "not_specified", "Not specified"


class TimeOfDay(models.TextChoices):
    MORNING = "morning", "Morning"
    NOON = "noon", "Noon"
    EVENING = "evening", "Evening"
    NIGHT = "night", "Night"
    CUSTOM = "custom", "Custom"


class VerificationStatus(models.TextChoices):
    MATCHED = "matched", "Matched"
    POSSIBLE_MATCH = "possible_match", "Possible match"
    NOT_VERIFIED = "not_verified", "Not verified"


def prescription_upload_path(instance, filename):
    """
    Where an uploaded image is saved: media/prescriptions/<user_id>/<random>.jpg
    The patient's original file name is NOT used as a path (it is stored as text only).
    """
    extension = filename.rsplit(".", 1)[-1].lower()
    return f"prescriptions/{instance.patient_id}/{uuid.uuid4().hex}.{extension}"


# ==================================================
# SECTION 2: Prescription  (table: medication_prescription)
# One uploaded prescription image and Gemini's validated draft.
# ==================================================
class Prescription(models.Model):
    class Status(models.TextChoices):
        UPLOADED = "uploaded", "Uploaded"                       # image accepted, analysis running
        ANALYZED = "analyzed", "Analyzed"                       # waiting for patient review
        ANALYSIS_FAILED = "analysis_failed", "Analysis failed"  # Gemini/validation failed
        SAVED = "saved", "Saved"                                # patient confirmed medicines

    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="prescriptions")
    image = models.ImageField(upload_to=prescription_upload_path, blank=True)
    original_filename = models.CharField(max_length=255)
    file_size_bytes = models.PositiveIntegerField()
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.UPLOADED)
    # Cleaned Gemini output + verification results + vitals (PostgreSQL JSONB).
    extracted_data = models.JSONField(null=True, blank=True)
    error_message = models.CharField(max_length=255, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    analyzed_at = models.DateTimeField(null=True, blank=True)

    def __str__(self):
        return f"Prescription {self.id} ({self.status})"


# ==================================================
# SECTION 3: Medicine  (table: medication_medicine)
# One medicine on the patient's list. Only created by the patient
# (manual add) or by confirming reviewed AI results.
# ==================================================
class Medicine(models.Model):
    class Source(models.TextChoices):
        MANUAL = "manual", "Added manually"
        PRESCRIPTION = "prescription", "From prescription"

    # --- Ownership & origin ---
    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="medicines")
    prescription = models.ForeignKey(
        Prescription, null=True, blank=True, on_delete=models.SET_NULL, related_name="medicines"
    )
    source = models.CharField(max_length=20, choices=Source.choices, default=Source.MANUAL)

    # --- What the patient confirmed ---
    name = models.CharField(max_length=120)
    generic_name = models.CharField(max_length=120, blank=True)
    strength = models.CharField(max_length=50, blank=True)
    form = models.CharField(max_length=20, choices=MedicineForm.choices, blank=True)
    purpose = models.CharField(max_length=120, blank=True)
    dosage_amount = models.CharField(max_length=50)
    food_instruction = models.CharField(
        max_length=20, choices=FoodInstruction.choices, default=FoodInstruction.NOT_SPECIFIED
    )
    instructions = models.TextField(blank=True)
    duration_days = models.PositiveSmallIntegerField(null=True, blank=True)  # NULL = ongoing / not stated
    start_date = models.DateField(default=timezone.localdate)
    end_date = models.DateField(null=True, blank=True)  # calculated, see calculate_end_date()
    is_active = models.BooleanField(default=True)
    reminder_enabled = models.BooleanField(default=False)

    # --- What the AI read (never overwritten) ---
    extracted_name = models.CharField(max_length=120, blank=True)

    # --- What the catalogue said (only if the patient selected an entry) ---
    # Copied from CatalogueMedicine so re-importing the catalogue never changes a patient's record.
    verification_status = models.CharField(
        max_length=20, choices=VerificationStatus.choices, default=VerificationStatus.NOT_VERIFIED
    )
    catalogue_medicine_id = models.PositiveIntegerField(null=True, blank=True)  # CatalogueMedicine.brand_id
    catalogue_name = models.CharField(max_length=120, blank=True)
    catalogue_generic = models.CharField(max_length=255, blank=True)
    catalogue_strength = models.CharField(max_length=60, blank=True)
    catalogue_company = models.CharField(max_length=120, blank=True)

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["name"]
        indexes = [models.Index(fields=["patient", "name"])]

    def __str__(self):
        return f"{self.name} {self.strength}".strip()

    def calculate_end_date(self):
        """
        Sets end_date from start_date + duration.
        Example: start 2026-11-01, 3 days → end 2026-11-03 (the 1st, 2nd and 3rd).
        """
        if self.duration_days:
            self.end_date = self.start_date + timedelta(days=self.duration_days - 1)
        else:
            self.end_date = None

    def clear_catalogue_match(self):
        """Removes the catalogue link, e.g. when the patient renames the medicine."""
        self.verification_status = VerificationStatus.NOT_VERIFIED
        self.catalogue_medicine_id = None
        self.catalogue_name = ""
        self.catalogue_generic = ""
        self.catalogue_strength = ""
        self.catalogue_company = ""


# ==================================================
# SECTION 4: DoseSchedule  (table: medication_doseschedule)
# One time of day a medicine is taken. Napa 3×/day = 3 rows.
# ==================================================
class DoseSchedule(models.Model):
    # Default clock times when only "morning/noon/night" is known (matches the design).
    DEFAULT_TIMES = {
        TimeOfDay.MORNING: "08:00",
        TimeOfDay.NOON: "14:00",
        TimeOfDay.EVENING: "18:00",
        TimeOfDay.NIGHT: "20:00",
    }

    medicine = models.ForeignKey(Medicine, on_delete=models.CASCADE, related_name="doses")
    time_of_day = models.CharField(max_length=10, choices=TimeOfDay.choices)
    dose_time = models.TimeField()

    class Meta:
        ordering = ["dose_time"]
        constraints = [
            models.UniqueConstraint(fields=["medicine", "dose_time"], name="unique_dose_time_per_medicine"),
        ]

    def __str__(self):
        return f"{self.medicine.name} at {self.dose_time:%H:%M}"


# ==================================================
# SECTION 5: CatalogueMedicine  (table: medication_cataloguemedicine)
# Read-only reference list of Bangladeshi medicines, imported once with:
#   python manage.py import_medicine_catalogue data/bd_medicines.csv
# Source: Hugging Face "Mahadih534/all-Bangladeshi-medicines" (CC BY 2.0,
# originally collected from medex.com.bd).
# ==================================================
class CatalogueMedicine(models.Model):
    brand_id = models.PositiveIntegerField(unique=True)       # dataset's own ID (safe re-import)
    brand_name = models.CharField(max_length=120, db_index=True)
    generic = models.CharField(max_length=255, blank=True)
    strength = models.CharField(max_length=60, blank=True)
    dosage_form = models.CharField(max_length=60, blank=True)
    manufacturer = models.CharField(max_length=120, blank=True)
    medicine_type = models.CharField(max_length=20, blank=True)  # allopathic / herbal

    class Meta:
        ordering = ["brand_name"]

    def __str__(self):
        return f"{self.brand_name} {self.strength}".strip()


class MedicalDocument(models.Model):
    """Private original upload, independent of Render's ephemeral filesystem."""
    class Kind(models.TextChoices):
        PRESCRIPTION = 'prescription', 'Prescription'
        LAB_REPORT = 'lab_report', 'Lab report'
        UNCLASSIFIED = 'unclassified', 'Unclassified document'

    patient = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE,
                                related_name='medical_documents')
    prescription = models.OneToOneField(Prescription, null=True, blank=True,
                                        on_delete=models.CASCADE, related_name='original_document')
    kind = models.CharField(max_length=16, choices=Kind.choices, default=Kind.UNCLASSIFIED)
    filename = models.CharField(max_length=255)
    mime_type = models.CharField(max_length=32)
    content = models.BinaryField(editable=False)
    size_bytes = models.PositiveIntegerField()
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at', '-pk']
        indexes = [models.Index(fields=['patient', 'kind', '-created_at'], name='meddoc_patient_kind_idx')]
