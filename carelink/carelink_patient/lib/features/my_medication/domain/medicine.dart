// ==================================================
// MODEL: Medicine
// PURPOSE: One medicine on the patient's list (page 1).
// MATCHES: Django MedicineSerializer (see docs/api_documentation.md, "Medicine object").
// ==================================================

import 'catalogue_medicine.dart';
import 'dose_schedule.dart';

class Medicine {
  final int? id; // null = not saved yet (new medicine in the Add sheet)
  final String name;
  final String genericName;
  final String strength;
  final String form; // tablet / capsule / syrup / ... or ''
  final String purpose;
  final String dosageAmount;
  final String
  foodInstruction; // before_food / after_food / with_food / not_specified
  final String instructions;
  final int? durationDays;
  final String? startDate; // "YYYY-MM-DD"
  final String? endDate;
  final bool isActive;
  final bool reminderEnabled;
  final String source; // manual / prescription
  final String extractedName; // what the AI read ('' for manual)
  final String verificationStatus; // matched / not_verified
  final CatalogueMedicine? catalogue; // entry the patient selected, if any
  final List<DoseSchedule> doses;

  const Medicine({
    this.id,
    required this.name,
    this.genericName = '',
    this.strength = '',
    this.form = '',
    this.purpose = '',
    required this.dosageAmount,
    this.foodInstruction = 'not_specified',
    this.instructions = '',
    this.durationDays,
    this.startDate,
    this.endDate,
    this.isActive = true,
    this.reminderEnabled = false,
    this.source = 'manual',
    this.extractedName = '',
    this.verificationStatus = 'not_verified',
    this.catalogue,
    this.doses = const [],
  });

  factory Medicine.fromJson(Map<String, dynamic> json) {
    final catalogueJson = json['catalogue'] as Map<String, dynamic>?;
    return Medicine(
      id: json['id'] as int?,
      name: json['name'] as String,
      genericName: (json['generic_name'] as String?) ?? '',
      strength: (json['strength'] as String?) ?? '',
      form: (json['form'] as String?) ?? '',
      purpose: (json['purpose'] as String?) ?? '',
      dosageAmount: json['dosage_amount'] as String,
      foodInstruction: (json['food_instruction'] as String?) ?? 'not_specified',
      instructions: (json['instructions'] as String?) ?? '',
      durationDays: json['duration_days'] as int?,
      startDate: json['start_date'] as String?,
      endDate: json['end_date'] as String?,
      isActive: (json['is_active'] as bool?) ?? true,
      reminderEnabled: (json['reminder_enabled'] as bool?) ?? false,
      source: (json['source'] as String?) ?? 'manual',
      extractedName: (json['extracted_name'] as String?) ?? '',
      verificationStatus:
          (json['verification_status'] as String?) ?? 'not_verified',
      catalogue: catalogueJson == null
          ? null
          : CatalogueMedicine.fromSavedJson(catalogueJson),
      doses: ((json['doses'] as List?) ?? [])
          .map((dose) => DoseSchedule.fromJson(dose as Map<String, dynamic>))
          .toList(),
    );
  }

  /// The fields the patient can edit. Used for POST (add) and PATCH (edit).
  /// Read-only fields (id, source, extracted_name, verification_status...) are never sent.
  Map<String, dynamic> toEditableJson() => {
    'name': name,
    'generic_name': genericName,
    'strength': strength,
    'form': form,
    'purpose': purpose,
    'dosage_amount': dosageAmount,
    'food_instruction': foodInstruction,
    'instructions': instructions,
    'duration_days': durationDays,
    if (startDate != null) 'start_date': startDate,
    'reminder_enabled': reminderEnabled,
    'doses': doses.map((dose) => dose.toJson()).toList(),
  };

  /// Body for POST /medicines/ (adds the catalogue choice, if the patient picked one).
  /// Only the ID is sent; the server reads the catalogue details from its own table.
  Map<String, dynamic> toCreateJson() => {
    ...toEditableJson(),
    if (catalogue != null)
      'catalogue_medicine_id': catalogue!.catalogueMedicineId,
  };

  /// "Napa 500 mg"
  String get displayName => strength.isEmpty ? name : '$name $strength';

  /// "Paracetamol • Pain Relief & Fever" (subtitle in the design)
  String get subtitle =>
      [genericName, purpose].where((part) => part.isNotEmpty).join(' • ');

  /// "1 tablet, After Food"
  String get dosageSummary {
    final food = foodInstructionLabels[foodInstruction];
    return food == null ? dosageAmount : '$dosageAmount, $food';
  }

  /// A schedule explicitly selected by the patient in the review or add form.
  int? get confirmedIntervalDays {
    final match = RegExp(
      r'^every\s+(\d+)\s+days?\b',
      caseSensitive: false,
    ).firstMatch(instructions);
    final days = match == null ? null : int.tryParse(match.group(1)!);
    return days != null && days >= 1 && days <= 30 ? days : null;
  }

  String get frequencyLabel {
    final days = confirmedIntervalDays;
    if (days == null) return 'Confirm schedule';
    if (days == 1) return 'Daily';
    if (days == 7) return 'Weekly';
    return 'Every $days days';
  }

  /// True if the course has ended (end date is before today).
  bool get hasEnded {
    if (endDate == null) return false;
    final today = DateTime.now();
    return DateTime.parse(endDate!)
        .isBefore(DateTime(today.year, today.month, today.day));
  }

  static const Map<String, String> foodInstructionLabels = {
    'before_food': 'Before Food',
    'after_food': 'After Food',
    'with_food': 'With Food',
  };

  static const List<String> forms = [
    'tablet',
    'capsule',
    'syrup',
    'injection',
    'drops',
    'cream',
    'inhaler',
    'other',
  ];
}
