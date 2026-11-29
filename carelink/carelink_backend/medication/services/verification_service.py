# ==================================================
# VERIFICATION SERVICE
# PURPOSE: Checks an AI-extracted medicine name against the Bangladesh
#          medicine catalogue (our local PostgreSQL table) and gives it
#          one of three statuses:
#             MATCHED        - a catalogue entry has exactly this name
#             POSSIBLE_MATCH - similar names exist (maybe a misread, e.g. "Nepa" → "Napa")
#             NOT_VERIFIED   - nothing close found, or the catalogue is not imported
#
# IMPORTANT RULES:
#   - This code NEVER changes the extracted name. It only returns suggestions;
#     the patient decides.
#   - "Not verified" does NOT mean the medicine doesn't exist.
#   - "Matched" does NOT mean the prescription was read correctly or that the
#     medicine is medically appropriate.
#
# USED BY: views.prescription_analyze, views.catalogue_search
# SECTIONS: 1 Settings · 2 Normalise names · 3 Search the catalogue
#           4 Score by similarity · 5 Decide the status
# ==================================================

import re
from difflib import SequenceMatcher, get_close_matches

from medication.models import VerificationStatus
from medication.services import local_catalogue_service


# ==================================================
# SECTION 1: Settings
# ==================================================
MATCH_THRESHOLD = 0.75   # similarity needed for "Possible match" (0.0–1.0; tune with real prescriptions)
MAX_SUGGESTIONS = 5      # suggestions shown per extracted medicine
MAX_CLOSE_NAMES = 25     # how many close spellings to look at (many short names tie)


class CatalogueUnavailableError(Exception):
    """The catalogue table is empty (the CSV was never imported)."""


# ==================================================
# SECTION 2: Normalise names
# "Tab. NAPA 500mg" → "napa", so we compare names, not formatting.
# ==================================================
FORM_WORDS = r"\b(tab|tabs|tablet|tablets|cap|caps|capsule|capsules|syp|syrup|susp|suspension|inj|injection|drop|drops|cream|oint|ointment|gel)\b"
STRENGTH_PATTERN = r"\d+(\.\d+)?\s*(mg|mcg|gm|g|ml|iu|%)(\s*/\s*\d*(\.\d+)?\s*(ml|mg|g))?"


def normalize_medicine_name(name):
    """Lowercase, remove strength ("500mg"), form words ("tab") and punctuation."""
    if not name:
        return ""
    text = name.lower()
    text = re.sub(STRENGTH_PATTERN, " ", text)
    text = re.sub(r"[^\w\s]|_", " ", text)   # punctuation → space
    text = re.sub(FORM_WORDS, " ", text)
    return re.sub(r"\s+", " ", text).strip()


def normalize_strength(strength):
    """"500 mg" and "500mg" should count as the same strength."""
    return re.sub(r"\s+", "", (strength or "").lower())


# ==================================================
# SECTION 3: Search the catalogue
# Two ways to find candidates, then both are scored the same way:
#   a) CLOSE SPELLINGS: compare with EVERY brand name in the catalogue
#      (difflib.get_close_matches), so a mistake anywhere in the word is
#      caught, even the first letter: "Nepa" → "Napa", "Mapa" → "Napa".
#   b) CONTAINS: brand names that contain the text ("napa" → "Napa Extra").
# ==================================================

# Normalised brand names are calculated once and reused, because the list
# only changes when the CSV is imported again. Stored as:
#   {"version": (21714, 21714), "names": {"napa": {"Napa"}, "napa extra": {"Napa Extra"}, ...}}
_name_index = {"version": None, "names": {}}


def normalised_brand_names():
    """Returns {normalised name: {original brand names}}; rebuilt when the catalogue changes."""
    version = local_catalogue_service.catalogue_version()
    if _name_index["version"] != version:
        names = {}
        for brand_name in local_catalogue_service.all_brand_names():
            names.setdefault(normalize_medicine_name(brand_name), set()).add(brand_name)
        _name_index.update(version=version, names=names)
    return _name_index["names"]


def get_match_tier(clean_name, item_name):
    """
    Precision tiers (lower tier number = better match):
      Tier 1: Exact name match (e.g. "napa" == "napa")
      Tier 2: Brand starts with query prefix (e.g. "napa", "napa extra", "naprosyn" start with "nap")
      Tier 3: Another word in brand starts with query (e.g. "h-nap" has word starting with "nap")
      Tier 4: Substring contains query (e.g. "anaprox" contains "nap")
      Tier 5: Close spelling / typo match from difflib (e.g. "nepa" -> "napa")
    """
    norm = normalize_medicine_name(item_name)
    if norm == clean_name:
        return 1
    if norm.startswith(clean_name):
        return 2
    words = norm.split()
    if any(word.startswith(clean_name) for word in words[1:]):
        return 3
    if clean_name in norm:
        return 4
    return 5


def search_catalogue(clean_name):
    """
    Finds catalogue rows that could be the medicine `clean_name` (already normalised).
    Prioritises brands starting with `clean_name`, followed by word prefix matches,
    substring matches, and close spelling typo matches.
    Returns: list of catalogue dicts (may be empty).
    Raises: CatalogueUnavailableError if the catalogue was never imported.
    """
    if not local_catalogue_service.has_local_catalogue():
        raise CatalogueUnavailableError("The medicine catalogue has not been imported.")

    names = normalised_brand_names()

    # 1. Brands that start with the query prefix (e.g. "nap" → "Napa", "Naprosyn")
    starts_brands = {
        brand
        for key, brands in names.items()
        if key.startswith(clean_name)
        for brand in brands
    }

    # 2. Brands where a subsequent word starts with the query (e.g. "H-Nap")
    word_starts_brands = {
        brand
        for key, brands in names.items()
        if any(w.startswith(clean_name) for w in key.split()[1:])
        for brand in brands
    }

    # 3. Brands containing the query anywhere as substring (e.g. "Anaprox")
    contains_brands = {
        brand
        for key, brands in names.items()
        if clean_name in key
        for brand in brands
    }

    # Also query the database to cover any fresh rows before index rebuild
    contains_brands.update(local_catalogue_service.brand_names_starting(clean_name))
    contains_brands.update(local_catalogue_service.brand_names_containing(clean_name))

    # 4. Close spellings / typo matches (difflib, e.g. "nepa" → "Napa")
    close_spellings = get_close_matches(clean_name, names.keys(), n=MAX_CLOSE_NAMES, cutoff=MATCH_THRESHOLD)
    fuzzy_brands = {brand for key in close_spellings for brand in names[key]}

    all_brands = starts_brands | word_starts_brands | contains_brands | fuzzy_brands
    return local_catalogue_service.medicines_with_brand_names(all_brands)


# ==================================================
# SECTION 4: Score by similarity
# difflib (built into Python) gives 0.0 (different) … 1.0 (identical).
# ==================================================
def rank_by_similarity(clean_name, results, extracted_strength=None, extracted_form=None):
    """
    Adds a "similarity" score to each result and sorts best first:
      1. Match tier: exact match (Tier 1) → starts with query (Tier 2) →
         word starts with (Tier 3) → contains query (Tier 4) → close spelling (Tier 5)
      2. Same strength as the prescription (if specified)
      3. Same form as the prescription (if specified)
      4. For prefix matches: shorter brand names first ("Napa" before "Naprosyn" for "nap")
      5. Higher difflib similarity ratio
    """
    wanted_strength = normalize_strength(extracted_strength)
    wanted_form = (extracted_form or "").lower()

    def sort_key(result):
        tier = get_match_tier(clean_name, result["name"])
        same_strength = bool(wanted_strength) and normalize_strength(result["strength"]) == wanted_strength
        same_form = bool(wanted_form) and result["dosage_form"].lower().startswith(wanted_form)
        sim = result["similarity"]
        return (
            tier,
            not same_strength,  # True (matches) comes before False
            not same_form,      # True (matches) comes before False
            len(result["name"]) if tier in (1, 2) else 0,
            -sim,
            result["name"],
        )

    scored = [
        {**result, "similarity": round(SequenceMatcher(None, clean_name, normalize_medicine_name(result["name"])).ratio(), 2)}
        for result in results
    ]
    return sorted(scored, key=sort_key)


def one_row_per_brand(ranked_results):
    """Keeps only the best row of each brand, so 5 suggestions = 5 different brands."""
    seen_brands = set()
    best_rows = []
    for result in ranked_results:
        if result["name"] not in seen_brands:
            seen_brands.add(result["name"])
            best_rows.append(result)
    return best_rows


# ==================================================
# SECTION 5: Decide the status
# ==================================================
def verify_medicine_name(extracted_name, extracted_strength=None, extracted_form=None):
    """
    Checks one extracted name (strength and form only help to ORDER the suggestions).

    Returns a dict:
        {
          "status": "matched" | "possible_match" | "not_verified",
          "reason": "exact_name_match" | "similar_names_found" | "no_match"
                    | "lookup_unavailable" | "name_missing",
          "suggestions": [ up to 5 different brands with similarity, best first ]
        }
    """
    clean_name = normalize_medicine_name(extracted_name)
    if not clean_name:
        return _result(VerificationStatus.NOT_VERIFIED, "name_missing")

    try:
        results = search_catalogue(clean_name)
    except CatalogueUnavailableError:
        return _result(VerificationStatus.NOT_VERIFIED, "lookup_unavailable")

    ranked = rank_by_similarity(clean_name, results, extracted_strength, extracted_form)
    similar = [result for result in ranked if result["similarity"] >= MATCH_THRESHOLD]
    suggestions = one_row_per_brand(similar)[:MAX_SUGGESTIONS]

    if suggestions and suggestions[0]["similarity"] == 1.0:   # exact names are always sorted first
        return _result(VerificationStatus.MATCHED, "exact_name_match", suggestions)
    if suggestions:
        return _result(VerificationStatus.POSSIBLE_MATCH, "similar_names_found", suggestions)
    return _result(VerificationStatus.NOT_VERIFIED, "no_match")


def _result(status, reason, suggestions=None):
    """Builds the verification dict in one consistent shape."""
    return {"status": status.value, "reason": reason, "suggestions": suggestions or []}
