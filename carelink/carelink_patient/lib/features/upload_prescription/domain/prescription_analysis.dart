// ==================================================
// MODELS: Prescription analysis (page 2)
// PURPOSE: Holds the AI analysis result and the patient's corrections.
//
//   PrescriptionAnalysis  ← response of POST /prescriptions/analyze/
//   PatientVitals         ← "vitals" part of that response
//   ExtractedMedicine     ← one medicine as the AI read it (never changed)
//   MedicineVerification  ← catalogue check result for that medicine
//   ReviewedMedicine      ← the patient's editable copy, sent to /confirm/
// ==================================================

import '../../my_medication/domain/catalogue_medicine.dart';
import '../../my_medication/domain/dose_schedule.dart';

class PrescriptionAnalysis {
  final int prescriptionId;
  final String originalFilename;
  final int fileSizeBytes;
  final bool isPrescription;
  final PatientVitals vitals;
  final List<ExtractedMedicine> medicines;
  final List<String> warnings;

  const PrescriptionAnalysis({
    required this.prescriptionId,
    required this.originalFilename,
    required this.fileSizeBytes,
    required this.isPrescription,
    required this.vitals,
    required this.medicines,
    required this.warnings,
  });

  factory PrescriptionAnalysis.fromJson(Map<String, dynamic> json) {
    return PrescriptionAnalysis(
      prescriptionId: json['prescription_id'] as int,
      originalFilename: json['original_filename'] as String,
      fileSizeBytes: json['file_size_bytes'] as int,
      isPrescription: json['is_prescription'] as bool,
      vitals: PatientVitals.fromJson(json['vitals'] as Map<String, dynamic>),
      medicines: (json['medicines'] as List)
          .map(
            (medicine) =>
                ExtractedMedicine.fromJson(medicine as Map<String, dynamic>),
          )
          .toList(),
      warnings: (json['warnings'] as List).cast<String>(),
    );
  }
}

class PatientVitals {
  final String? bloodPressure;
  final String? heartRate;
  final String? height;
  final String? weight;

  const PatientVitals({
    this.bloodPressure,
    this.heartRate,
    this.height,
    this.weight,
  });

  factory PatientVitals.fromJson(Map<String, dynamic> json) {
    return PatientVitals(
      bloodPressure: json['blood_pressure'] as String?,
      heartRate: json['heart_rate'] as String?,
      height: json['height'] as String?,
      weight: json['weight'] as String?,
    );
  }

  bool get isEmpty =>
      bloodPressure == null &&
      heartRate == null &&
      height == null &&
      weight == null;
}

/// One medicine exactly as the AI read it. Any field may be null.
class ExtractedMedicine {
  final int index;
  final String? name;
  final String? strength;
  final String? form;
  final String? dosageAmount;
  final String? frequencyText;
  final List<String> timesOfDay;
  final String? foodInstruction;
  final String? durationText;
  final int? durationDays;
  final String? instructions;
  final List<String> unclearFields;
  final MedicineVerification verification;
  final bool needsReview;

  const ExtractedMedicine({
    required this.index,
    this.name,
    this.strength,
    this.form,
    this.dosageAmount,
    this.frequencyText,
    this.timesOfDay = const [],
    this.foodInstruction,
    this.durationText,
    this.durationDays,
    this.instructions,
    this.unclearFields = const [],
    required this.verification,
    required this.needsReview,
  });

  factory ExtractedMedicine.fromJson(Map<String, dynamic> json) {
    final extracted = json['extracted'] as Map<String, dynamic>;
    return ExtractedMedicine(
      index: json['index'] as int,
      name: extracted['name'] as String?,
      strength: extracted['strength'] as String?,
      form: extracted['form'] as String?,
      dosageAmount: extracted['dosage_amount'] as String?,
      frequencyText: extracted['frequency_text'] as String?,
      timesOfDay: ((extracted['times_of_day'] as List?) ?? []).cast<String>(),
      foodInstruction: extracted['food_instruction'] as String?,
      durationText: extracted['duration_text'] as String?,
      durationDays: extracted['duration_days'] as int?,
      instructions: extracted['instructions'] as String?,
      unclearFields: ((extracted['unclear_fields'] as List?) ?? [])
          .cast<String>(),
      verification: MedicineVerification.fromJson(
        json['verification'] as Map<String, dynamic>,
      ),
      needsReview: json['needs_review'] as bool,
    );
  }
}

class MedicineVerification {
  final String status; // matched / possible_match / not_verified
  final String reason; // exact_name_match / similar_names_found / no_match / lookup_unavailable / name_missing
  final List<CatalogueMedicine> suggestions;

  const MedicineVerification({
    required this.status,
    required this.reason,
    this.suggestions = const [],
  });

  factory MedicineVerification.fromJson(Map<String, dynamic> json) {
    return MedicineVerification(
      status: json['status'] as String,
      reason: json['reason'] as String,
      suggestions: ((json['suggestions'] as List?) ?? [])
          .map(
            (suggestion) =>
                CatalogueMedicine.fromJson(suggestion as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

/// The patient's editable copy of one extracted medicine.
/// Starts from the AI values; the patient can change everything.
class ReviewedMedicine {
  final ExtractedMedicine extracted; // original AI reading (kept for display)
  String name;
  String genericName;
  String strength;
  String form;
  String dosageAmount;
  String foodInstruction;
  int? durationDays;
  String instructions;
  List<DoseSchedule> doses;
  bool reminderEnabled;
  CatalogueMedicine? selectedSuggestion; // catalogue entry the patient accepted
  bool selected; // checkbox: save this medicine?
  bool reviewed; // patient pressed "I've checked this" (or it needed no review)

  ReviewedMedicine({
    required this.extracted,
    required this.name,
    required this.genericName,
    required this.strength,
    required this.form,
    required this.dosageAmount,
    required this.foodInstruction,
    required this.durationDays,
    required this.instructions,
    required this.doses,
    required this.reminderEnabled,
    required this.selectedSuggestion,
    required this.selected,
    required this.reviewed,
  });

  /// Starting state for the review list:
  /// - strict patient safety: every AI-extracted medicine starts unticked and
  ///   unreviewed (reviewed = false, selected = false). The patient must open
  ///   the review sheet and confirm "I've checked this" before it can be saved.
  /// - an exact catalogue match is pre-selected as a suggestion; possible matches are NOT
  factory ReviewedMedicine.fromExtracted(ExtractedMedicine extracted) {
    return ReviewedMedicine(
      extracted: extracted,
      name: extracted.name ?? '',
      genericName: '',
      strength: extracted.strength ?? '',
      form: extracted.form ?? '',
      dosageAmount:
          (extracted.dosageAmount != null &&
              extracted.dosageAmount!.trim().isNotEmpty)
          ? extracted.dosageAmount!
          : '',
      foodInstruction: extracted.foodInstruction ?? 'not_specified',
      durationDays: extracted.durationDays,
      instructions: extracted.instructions ?? '',
      doses: const [], // Choose actual clock times during review; never assume them.
      reminderEnabled: false,
      selectedSuggestion:
          null, // Explicitly confirm the correct product, even if names match.
      selected: false,
      reviewed: false,
    );
  }

  /// Required information is present (the server checks the same rules).
  bool get isComplete =>
      name.trim().isNotEmpty &&
      dosageAmount.trim().isNotEmpty &&
      doses.isNotEmpty;

  /// Can this medicine be saved right now?
  bool get isReadyToSave => isComplete && reviewed;

  /// One item of the POST /prescriptions/{id}/confirm/ body.
  Map<String, dynamic> toConfirmJson() => {
    'extracted_index': extracted.index,
    'reviewed': reviewed,
    'name': name.trim(),
    'generic_name': genericName.trim(),
    'strength': strength.trim(),
    'form': form,
    'dosage_amount': dosageAmount.trim(),
    'food_instruction': foodInstruction,
    'instructions': instructions.trim(),
    'duration_days': durationDays,
    'reminder_enabled': reminderEnabled,
    'doses': doses.map((dose) => dose.toJson()).toList(),
    if (selectedSuggestion != null)
      'catalogue_medicine_id': selectedSuggestion!.catalogueMedicineId,
  };
}
