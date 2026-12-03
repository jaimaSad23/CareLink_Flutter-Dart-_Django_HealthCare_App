// ==================================================
// MODEL: CatalogueMedicine
// PURPOSE: One medicine from the Bangladesh medicine catalogue
//          (the list imported into the backend's PostgreSQL database).
// MATCHES (search result / suggestion):
//   {"catalogue_medicine_id": 23405, "name": "Napa Rapid", "generic": "Paracetamol",
//    "strength": "500 mg", "dosage_form": "Tablet", "company": "Beximco ...", "similarity": 0.94}
// ==================================================

class CatalogueMedicine {
  final int catalogueMedicineId; // the catalogue's own ID for this medicine
  final String name;
  final String generic;
  final String strength;
  final String dosageForm;
  final String company;
  final double? similarity; // only in prescription suggestions (0.0–1.0)

  const CatalogueMedicine({
    required this.catalogueMedicineId,
    required this.name,
    this.generic = '',
    this.strength = '',
    this.dosageForm = '',
    this.company = '',
    this.similarity,
  });

  factory CatalogueMedicine.fromJson(Map<String, dynamic> json) {
    return CatalogueMedicine(
      catalogueMedicineId: json['catalogue_medicine_id'] as int,
      name: json['name'] as String,
      generic: (json['generic'] as String?) ?? '',
      strength: (json['strength'] as String?) ?? '',
      dosageForm: (json['dosage_form'] as String?) ?? '',
      company: (json['company'] as String?) ?? '',
      similarity: (json['similarity'] as num?)?.toDouble(),
    );
  }

  /// The catalogue entry already saved on a medicine:
  /// {"id": 14742, "name": ..., "generic": ..., "strength": ..., "company": ...}
  factory CatalogueMedicine.fromSavedJson(Map<String, dynamic> json) {
    return CatalogueMedicine(
      catalogueMedicineId: json['id'] as int,
      name: json['name'] as String,
      generic: (json['generic'] as String?) ?? '',
      strength: (json['strength'] as String?) ?? '',
      company: (json['company'] as String?) ?? '',
    );
  }

  /// One-line description, e.g. "Paracetamol · 500 mg · Tablet · Beximco ..."
  String get details => [
    generic,
    strength,
    dosageForm,
    company,
  ].where((part) => part.isNotEmpty).join(' · ');
}
