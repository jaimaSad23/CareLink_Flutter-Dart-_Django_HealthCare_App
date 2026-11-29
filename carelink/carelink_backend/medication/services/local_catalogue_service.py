# ==================================================
# LOCAL CATALOGUE SERVICE  (the medicine catalogue)
# PURPOSE: Reads our PostgreSQL table `medication_cataloguemedicine`
#          (~21,700 Bangladeshi medicines imported from a public CSV with
#          `python manage.py import_medicine_catalogue data/bd_medicines.csv`).
#          No internet, no API key, no credits needed.
#          This file ONLY talks to the database; the matching logic lives in
#          verification_service.py.
# USED BY: services/verification_service.py
# ==================================================

from django.db.models import Count, Max

from medication.models import CatalogueMedicine

MAX_CONTAINS_NAMES = 30   # limit for "name contains the text" matches
MAX_ROWS = 250            # limit for rows returned in one search


def has_local_catalogue():
    """True if the catalogue was imported (the table has at least one row)."""
    return CatalogueMedicine.objects.exists()


def catalogue_version():
    """
    (number of rows, newest row id). It changes whenever medicines are added or
    removed, so callers know when to rebuild anything they calculated from the list.
    """
    stats = CatalogueMedicine.objects.aggregate(rows=Count("id"), newest=Max("id"))
    return stats["rows"], stats["newest"]


def all_brand_names():
    """Every different brand name, e.g. ["A-Cal", "Napa", "Napa Extra", ...]."""
    return list(CatalogueMedicine.objects.values_list("brand_name", flat=True).distinct())


def brand_names_starting(text, limit=50):
    """Brand names that start with the text (case-insensitive), e.g. "nap" → "Napa", "Naprosyn"."""
    return list(
        CatalogueMedicine.objects.filter(brand_name__istartswith=text)
        .values_list("brand_name", flat=True)
        .distinct()[:limit]
    )


def brand_names_containing(text):
    """Brand names that contain the text, e.g. "napa" → "Napa Extra", "Napa Rapid"."""
    return list(
        CatalogueMedicine.objects.filter(brand_name__icontains=text)
        .values_list("brand_name", flat=True)
        .distinct()[:MAX_CONTAINS_NAMES]
    )


def medicines_with_brand_names(brand_names):
    """
    All rows for the given brand names. One brand can have several rows
    (e.g. "Napa" 500 mg tablet, 120 mg/5 ml syrup, 125 mg suppository).

    Returns: list of dicts in the shape the app uses for suggestions:
        {catalogue_medicine_id, name, generic, strength, dosage_form, company}
    """
    rows = CatalogueMedicine.objects.filter(brand_name__in=brand_names)[:MAX_ROWS]
    return [
        {
            "catalogue_medicine_id": medicine.brand_id,
            "name": medicine.brand_name,
            "generic": medicine.generic,
            "strength": medicine.strength,
            "dosage_form": medicine.dosage_form,
            "company": medicine.manufacturer,
        }
        for medicine in rows
    ]


def find_by_brand_id(brand_id):
    """One catalogue row by its dataset ID, or None."""
    return CatalogueMedicine.objects.filter(brand_id=brand_id).first()
