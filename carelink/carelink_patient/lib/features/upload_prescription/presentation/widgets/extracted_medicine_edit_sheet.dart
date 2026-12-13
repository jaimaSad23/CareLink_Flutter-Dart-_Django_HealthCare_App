// ==================================================
// WIDGET: ExtractedMedicineEditSheet  (bottom sheet on page 2)
// PURPOSE: Lets the patient check and correct ONE AI-extracted medicine.
// SECTIONS: 1 Read From Prescription (original AI values, unclear ones highlighted)
//           2 Catalogue Suggestions ("Use this" / keep my name)
//           3 Modify Dosage & Schedule (dosage, food, dose times, duration, instructions/purpose)
//           4 "I've checked this" Button
// IMPORTANT: Name cannot be edited manually; patient chooses a catalogue suggestion
//            or keeps the extracted name. Only dosage, schedule, duration and purpose are editable.
// DATA FLOW: Changes are kept locally and copied into the ReviewedMedicine
//            only when "I've checked this" is pressed (returns true).
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../my_medication/domain/catalogue_medicine.dart';
import '../../../my_medication/domain/dose_schedule.dart';
import '../../../my_medication/domain/medicine.dart';
import '../../domain/prescription_analysis.dart';
import '../../../my_medication/presentation/widgets/dose_times_editor.dart';
import '../../../my_medication/presentation/widgets/frequency_schedule_selector.dart';
import '../../../my_medication/presentation/widgets/verification_badge.dart';

class ExtractedMedicineEditSheet extends StatefulWidget {
  final ReviewedMedicine medicine;

  const ExtractedMedicineEditSheet({super.key, required this.medicine});

  /// Opens the sheet. Returns true if the patient confirmed the medicine.
  static Future<bool> show(
    BuildContext context,
    ReviewedMedicine medicine,
  ) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true, // keeps the sheet below the status bar
      backgroundColor: const Color(0xFFF0FBF5),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ExtractedMedicineEditSheet(medicine: medicine),
    );
    return confirmed ?? false;
  }

  @override
  State<ExtractedMedicineEditSheet> createState() =>
      _ExtractedMedicineEditSheetState();
}

class _ExtractedMedicineEditSheetState
    extends State<ExtractedMedicineEditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name,
      _generic,
      _strength,
      _dosage,
      _duration,
      _instructions;
  late String _form, _foodInstruction;
  late List<DoseSchedule> _doses;
  late bool _reminderEnabled;
  CatalogueMedicine? _selectedSuggestion;
  bool _isDaily = true;
  int _intervalDays = 7;

  ExtractedMedicine get _extracted => widget.medicine.extracted;
  bool _isUnclear(String field) => _extracted.unclearFields.contains(field);

  @override
  void initState() {
    super.initState();
    final medicine = widget.medicine;
    _name = TextEditingController(text: medicine.name);
    _generic = TextEditingController(text: medicine.genericName);
    _strength = TextEditingController(text: medicine.strength);
    _dosage = TextEditingController(text: medicine.dosageAmount);
    _duration = TextEditingController(
      text: medicine.durationDays?.toString() ?? '',
    );
    _instructions = TextEditingController(text: medicine.instructions);
    _form = Medicine.forms.contains(medicine.form) ? medicine.form : '';
    _foodInstruction = medicine.foodInstruction;
    _doses = [...medicine.doses];
    _reminderEnabled = medicine.reminderEnabled;
    _selectedSuggestion = medicine.selectedSuggestion;

    // Detect frequency interval from API extraction and existing instructions
    final freq = (_extracted.frequencyText ?? '').toLowerCase();
    // Use the user's previously confirmed interval, not unrelated duration text.
    final instr = medicine.reviewed ? medicine.instructions.toLowerCase() : '';
    int? parsedDays;
    if (freq == 'weekly' || instr.startsWith('weekly')) {
      parsedDays = 7;
    } else if (freq == 'monthly') {
      parsedDays = 30;
    } else if (freq.contains('alternate') || freq.contains('every other')) {
      parsedDays = 2;
    } else {
      final match = RegExp(r'every\s+(\d+)\s+days?').firstMatch('$freq $instr');
      if (match != null) {
        parsedDays = int.tryParse(match.group(1)!);
      }
    }
    if (parsedDays != null && parsedDays > 1) {
      _isDaily = false;
      _intervalDays = parsedDays.clamp(1, 30);
    } else {
      _isDaily = true;
      _intervalDays = 7;
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _generic,
      _strength,
      _dosage,
      _duration,
      _instructions,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Patient chose a catalogue suggestion: copy its name/generic/strength into the form.
  void _onUseSuggestion(CatalogueMedicine suggestion) {
    setState(() {
      _selectedSuggestion = suggestion;
      _name.text = suggestion.name;
      if (suggestion.generic.isNotEmpty) _generic.text = suggestion.generic;
      // Never overwrite a transcribed strength with a catalogue suggestion.
    });
  }

  /// Patient wants the name as read from the prescription, not a suggestion.
  void _onKeepOriginalName() {
    setState(() {
      _selectedSuggestion = null;
      _name.text = _extracted.name ?? '';
      _generic.clear();
      _strength.text = _extracted.strength ?? '';
    });
  }

  /// Copies the edited values into the ReviewedMedicine and marks it reviewed.
  void _onConfirmChecked() {
    if (!_formKey.currentState!.validate()) return;
    if (_doses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one dose time.')),
      );
      return;
    }
    final medicine = widget.medicine;
    String finalInstructions = _instructions.text.trim();
    finalInstructions = finalInstructions
        .replaceAll(
          RegExp(r'^Every\s+\d+\s+days?\s*•?\s*', caseSensitive: false),
          '',
        )
        .trim();
    final prefix = _isDaily ? 'Every 1 day' : 'Every $_intervalDays days';
    finalInstructions = finalInstructions.isEmpty
        ? prefix
        : '$prefix • $finalInstructions';

    medicine
      ..name = _name.text.trim()
      ..genericName = _generic.text.trim()
      ..strength = _strength.text.trim()
      ..form = _form
      ..dosageAmount = _dosage.text.trim()
      ..foodInstruction = _foodInstruction
      ..durationDays = int.tryParse(_duration.text.trim())
      ..instructions = finalInstructions
      ..doses = _doses
      ..reminderEnabled = _reminderEnabled
      // A suggestion only counts if the name still matches it.
      ..selectedSuggestion =
          (_selectedSuggestion != null &&
              _selectedSuggestion!.name.toLowerCase() ==
                  _name.text.trim().toLowerCase())
          ? _selectedSuggestion
          : null
      ..reviewed = true
      ..selected = true;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final verification = _extracted.verification;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Check this medicine',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const Text(
                  'Compare with your paper prescription. AI can misread handwriting.',
                  style: TextStyle(color: muted),
                ),
                const SizedBox(height: 16),

                // SECTION 1: Read From Prescription
                _sectionTitle('Read from prescription'),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: mintSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _originalRow('Name', _extracted.name, 'name'),
                      _originalRow('Strength', _extracted.strength, 'strength'),
                      _originalRow(
                        'Dosage',
                        _extracted.dosageAmount,
                        'dosage_amount',
                      ),
                      _originalRow(
                        'Pattern',
                        _extracted.frequencyText,
                        'frequency_text',
                      ),
                      _originalRow(
                        'Duration',
                        _extracted.durationText,
                        'duration_text',
                      ),
                      _originalRow(
                        'Notes',
                        _extracted.instructions,
                        'instructions',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // SECTION 2: Catalogue Suggestions (only needed for possible matches / misreads)
                _sectionTitle('Catalogue check'),
                Row(
                  children: [
                    VerificationBadge(
                      status: verification.status,
                      reason: verification.reason,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _verificationExplanation(verification),
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
                if (verification.status == 'possible_match') ...[
                  for (final suggestion in verification.suggestions)
                    Card(
                      margin: const EdgeInsets.only(top: 8),
                      child: ListTile(
                        title: Text(
                          suggestion.strength.isEmpty
                              ? suggestion.name
                              : '${suggestion.name} ${suggestion.strength}',
                        ),
                        subtitle: Text(suggestion.details),
                        trailing:
                            _selectedSuggestion?.catalogueMedicineId ==
                                suggestion.catalogueMedicineId
                            ? const Icon(Icons.check_circle, color: green)
                            : TextButton(
                                onPressed: () => _onUseSuggestion(suggestion),
                                child: const Text('Use this'),
                              ),
                      ),
                    ),
                  if (_selectedSuggestion != null &&
                      (_extracted.name ?? '').isNotEmpty)
                    TextButton(
                      onPressed: _onKeepOriginalName,
                      child: Text(
                        'Keep the name as read: "${_extracted.name}"',
                      ),
                    ),
                ],
                const SizedBox(height: 16),

                // SECTION 3: Modify Dosage & Schedule
                _sectionTitle('Dosage, schedule & instructions'),
                const Text(
                  'Confirm the dose and select clock times according to the actual prescription. Do not guess unclear instructions.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: mintSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.medication_outlined,
                          color: green,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _name.text.isEmpty
                                  ? 'Name unreadable'
                                  : _name.text,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (_generic.text.isNotEmpty ||
                                _strength.text.isNotEmpty ||
                                _form.isNotEmpty)
                              Text(
                                [
                                  _generic.text,
                                  _strength.text,
                                  _form.isNotEmpty
                                      ? (_form[0].toUpperCase() +
                                            _form.substring(1))
                                      : '',
                                ].where((s) => s.isNotEmpty).join(' • '),
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 13,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _textField(
                  _name,
                  'Confirmed medicine name *',
                  'name',
                  required: true,
                  maxLength: 120,
                ),
                _textField(
                  _strength,
                  'Confirmed strength (as prescribed)',
                  'strength',
                  maxLength: 50,
                ),
                const Text(
                  'Catalogue matches are name suggestions only, not substitute medicines. Verify the exact product with a pharmacist.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                Row(
                  children: [
                    Expanded(
                      child: _textField(
                        _dosage,
                        'Dosage * (e.g. 1 tablet, 2 tsp)',
                        'dosage_amount',
                        required: true,
                        maxLength: 50,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: DropdownButtonFormField<String>(
                          initialValue: _foodInstruction,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Food',
                            helperText: _isUnclear('food_instruction')
                                ? 'Unclear, please check'
                                : null,
                            helperStyle: const TextStyle(color: danger),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'not_specified',
                              child: Text('Not specified'),
                            ),
                            DropdownMenuItem(
                              value: 'before_food',
                              child: Text('Before food'),
                            ),
                            DropdownMenuItem(
                              value: 'after_food',
                              child: Text('After food'),
                            ),
                            DropdownMenuItem(
                              value: 'with_food',
                              child: Text('With food'),
                            ),
                          ],
                          onChanged: (value) => setState(
                            () => _foodInstruction = value ?? 'not_specified',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                FrequencyScheduleSelector(
                  isDaily: _isDaily,
                  intervalDays: _intervalDays,
                  onDailyChanged: (daily) => setState(() => _isDaily = daily),
                  onIntervalDaysChanged: (days) =>
                      setState(() => _intervalDays = days),
                ),
                DoseTimesEditor(
                  doses: _doses,
                  highlightAsUnclear:
                      _isUnclear('times_of_day') ||
                      _isUnclear('frequency_text'),
                  onChanged: (doses) => setState(() => _doses = doses),
                ),
                const SizedBox(height: 12),
                _textField(
                  _duration,
                  'Confirmed duration in days (blank if ongoing)',
                  'duration_days',
                  number: true,
                ),
                _textField(
                  _instructions,
                  'Instructions / Purpose (e.g. for fever)',
                  'instructions',
                  maxLines: 2,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Set Reminder'),
                  subtitle: const Text(
                    'Enable only for a clinician-confirmed schedule.',
                  ),
                  value: _reminderEnabled,
                  onChanged: (value) =>
                      setState(() => _reminderEnabled = value),
                ),

                // SECTION 4: "I've checked this" Button
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _onConfirmChecked,
                  icon: const Icon(Icons.check),
                  label: const Text("I've checked this"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Plain-language meaning of the verification result.
  String _verificationExplanation(MedicineVerification verification) {
    switch (verification.reason) {
      case 'exact_name_match':
        return 'Found in the Bangladesh medicine list. This only means the name exists. Still compare it with your prescription.';
      case 'similar_names_found':
        return 'Similar names found in the Bangladesh medicine list. The name may have been misread. Choose one, or keep the name as read.';
      case 'lookup_unavailable':
        return 'The medicine list has not been loaded on the server, so the name could not be checked. Please check it carefully.';
      case 'name_missing':
        return 'The name could not be read. Please type it from your prescription.';
      default:
        return 'Not found in the catalogue. This does not mean the medicine does not exist. Please check the spelling.';
    }
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
    ),
  );

  Widget _originalRow(String label, String? value, String field) {
    final unclear = _isUnclear(field);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(color: muted, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              (value ?? 'not written') + (unclear ? '  (unclear)' : ''),
              style: TextStyle(
                fontSize: 13,
                color: unclear ? danger : (value == null ? muted : navy),
                fontWeight: unclear ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _textField(
    TextEditingController controller,
    String label,
    String? field, {
    bool required = false,
    int? maxLength,
    bool number = false,
    int maxLines = 1,
  }) {
    final unclear = field != null && _isUnclear(field);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLength: maxLength,
        maxLines: maxLines,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          counterText: '',
          helperText: unclear ? "Couldn't read clearly. Please check." : null,
          helperStyle: const TextStyle(color: danger),
        ),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (required && text.isEmpty) return 'Required';
          if (number && text.isNotEmpty) {
            final days = int.tryParse(text);
            if (days == null || days < 1 || days > 365) return 'Enter 1 to 365';
          }
          return null;
        },
      ),
    );
  }
}
