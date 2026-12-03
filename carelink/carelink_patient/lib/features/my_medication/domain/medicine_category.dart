// ==================================================
// MODEL: MedicineCategory
// PURPOSE: Classifies medicines into recognizable therapeutic categories
//          based on their active ingredient (generic name).
// NOTE: This category is a visual recognition hint to help patients
//       distinguish and identify medicines; it is NOT medical advice or clinical diagnosis.
// ==================================================

import 'package:flutter/material.dart';

class MedicineCategory {
  final String name;
  final String label;
  final Color colour;

  const MedicineCategory({
    required this.name,
    required this.label,
    required this.colour,
  });

  Color get color => colour;

  // SECTION 1: Pre-defined Categories
  static const antibiotic = MedicineCategory(
    name: 'antibiotic',
    label: 'Antibiotic',
    colour: Color(0xFFEF4444), // Red
  );

  static const painAndFever = MedicineCategory(
    name: 'pain_and_fever',
    label: 'Pain & Fever',
    colour: Color(0xFF2563EB), // Blue
  );

  static const stomach = MedicineCategory(
    name: 'stomach',
    label: 'Stomach / Acidity',
    colour: Color(0xFFF97316), // Orange
  );

  static const heart = MedicineCategory(
    name: 'heart',
    label: 'Heart / Blood thinner',
    colour: Color(0xFFEC4899), // Pink
  );

  static const bloodPressure = MedicineCategory(
    name: 'blood_pressure',
    label: 'Blood pressure',
    colour: Color(0xFF8B5CF6), // Purple
  );

  static const diabetes = MedicineCategory(
    name: 'diabetes',
    label: 'Diabetes',
    colour: Color(0xFF0D9488), // Teal
  );

  static const allergyAsthma = MedicineCategory(
    name: 'allergy_asthma',
    label: 'Allergy / Asthma',
    colour: Color(0xFF10B981), // Green
  );

  static const vitamin = MedicineCategory(
    name: 'vitamin',
    label: 'Vitamin / Supplement',
    colour: Color(0xFFD97706), // Amber-Yellow
  );

  static const general = MedicineCategory(
    name: 'general',
    label: 'General',
    colour: Color(0xFF6366F1), // Vibrant Indigo (replaces washed-out grey)
  );

  static const List<MedicineCategory> values = [
    antibiotic,
    painAndFever,
    stomach,
    heart,
    bloodPressure,
    diabetes,
    allergyAsthma,
    vitamin,
    general,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MedicineCategory && other.name == name);

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'MedicineCategory($label)';
}

// SECTION 2: Keyword Rules Table
class _CategoryKeywordRule {
  final MedicineCategory category;
  final List<String> keywords;

  const _CategoryKeywordRule(this.category, this.keywords);
}

const List<_CategoryKeywordRule> _categoryRules = [
  _CategoryKeywordRule(MedicineCategory.antibiotic, [
    'amoxicillin',
    'azithromycin',
    'cef',
    'ciprofloxacin',
    'doxycycline',
    'metronidazole',
    'flucloxacillin',
  ]),
  _CategoryKeywordRule(MedicineCategory.painAndFever, [
    'paracetamol',
    'ibuprofen',
    'diclofenac',
    'naproxen',
    'ketorolac',
  ]),
  _CategoryKeywordRule(MedicineCategory.stomach, [
    'omeprazole',
    'esomeprazole',
    'pantoprazole',
    'ranitidine',
    'famotidine',
    'domperidone',
  ]),
  _CategoryKeywordRule(MedicineCategory.heart, [
    'aspirin',
    'clopidogrel',
    'atorvastatin',
    'rosuvastatin',
  ]),
  _CategoryKeywordRule(MedicineCategory.bloodPressure, [
    'amlodipine',
    'losartan',
    'bisoprolol',
    'telmisartan',
    'olmesartan',
  ]),
  _CategoryKeywordRule(MedicineCategory.diabetes, [
    'metformin',
    'gliclazide',
    'sitagliptin',
    'linagliptin',
    'insulin',
  ]),
  _CategoryKeywordRule(MedicineCategory.allergyAsthma, [
    'cetirizine',
    'fexofenadine',
    'loratadine',
    'desloratadine',
    'montelukast',
    'salbutamol',
  ]),
  _CategoryKeywordRule(MedicineCategory.vitamin, [
    'vitamin',
    'calcium',
    'iron',
    'zinc',
    'folic',
  ]),
];

// SECTION 3: Classification Function
/// Returns the therapeutic recognition category for a generic medicine name.
/// Matches lowercase keywords in order; first match wins.
/// If no known keyword is found, returns MedicineCategory.general (never guesses).
MedicineCategory categoryForGeneric(String genericName) {
  final normalized = genericName.trim().toLowerCase();
  if (normalized.isEmpty) {
    return MedicineCategory.general;
  }

  for (final rule in _categoryRules) {
    for (final keyword in rule.keywords) {
      if (normalized.contains(keyword)) {
        return rule.category;
      }
    }
  }

  return MedicineCategory.general;
}
