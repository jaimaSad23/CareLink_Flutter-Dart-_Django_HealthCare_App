// ==================================================
// WIDGET: MedicineFormSheet  (bottom sheet on page 1)
// PURPOSE: ONE form for both "Add New Medicine" and "Edit / Edit Schedule".
// SECTIONS: 1 Header · 2 Catalogue Search (add mode only) · 3 Medicine Details
//           (name/generic/strength/form locked in edit mode)
//           4 Dose Schedule · 5 Instructions & Reminder · 6 Save Button
// DATA FLOW:
//   - Opened by my_medicine_screen.dart with MedicineFormSheet.show(...)
//   - Catalogue search runs through the onSearchCatalogue callback
//     (the screen calls the API; this widget never does)
//   - "Save" closes the sheet and RETURNS a Medicine to the screen,
//     which then calls createMedicine / updateMedicine.
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/catalogue_medicine.dart';
import '../../domain/dose_schedule.dart';
import '../../domain/medicine.dart';
import 'dose_times_editor.dart';
import 'frequency_schedule_selector.dart';

class MedicineFormSheet extends StatefulWidget {
  final Medicine? existing; // null = add mode
  final Future<List<CatalogueMedicine>> Function(String query)
  onSearchCatalogue;

  const MedicineFormSheet({
    super.key,
    this.existing,
    required this.onSearchCatalogue,
  });

  /// Opens the sheet and waits for the result (null if the patient closed it).
  static Future<Medicine?> show(
    BuildContext context, {
    Medicine? existing,
    required Future<List<CatalogueMedicine>> Function(String query)
    onSearchCatalogue,
  }) {
    return showModalBottomSheet<Medicine>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true, // keeps the sheet below the status bar
      backgroundColor: const Color(0xFFF0FBF5),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MedicineFormSheet(
        existing: existing,
        onSearchCatalogue: onSearchCatalogue,
      ),
    );
  }

  @override
  State<MedicineFormSheet> createState() => _MedicineFormSheetState();
}

class _MedicineFormSheetState extends State<MedicineFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name,
      _generic,
      _strength,
      _purpose,
      _dosage,
      _duration,
      _instructions;
  final _catalogueQuery = TextEditingController();
  late String _form, _foodInstruction;
  late List<DoseSchedule> _doses;
  late bool _reminderEnabled;
  bool _isDaily = true;
  int _intervalDays = 7;

  // Catalogue search state (add mode)
  CatalogueMedicine? _selectedCatalogue;
  List<CatalogueMedicine> _catalogueResults = [];
  bool _searching = false;
  bool _manualEntry = false;
  String? _searchMessage;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name = TextEditingController(text: existing?.name ?? '');
    _generic = TextEditingController(text: existing?.genericName ?? '');
    _strength = TextEditingController(text: existing?.strength ?? '');
    _purpose = TextEditingController(text: existing?.purpose ?? '');
    _dosage = TextEditingController(text: existing?.dosageAmount ?? '');
    _duration = TextEditingController(
      text: existing?.durationDays?.toString() ?? '',
    );
    _instructions = TextEditingController(text: existing?.instructions ?? '');
    _form = existing?.form ?? '';
    _foodInstruction = existing?.foodInstruction ?? 'not_specified';
    _doses = [...?existing?.doses];
    _reminderEnabled = existing?.reminderEnabled ?? false;

    // Detect frequency from instructions if editing
    if (existing != null) {
      final match = RegExp(
        r'every\s+(\d+)\s+days?',
        caseSensitive: false,
      ).firstMatch(existing.instructions);
      if (match != null) {
        _intervalDays = int.tryParse(match.group(1)!)?.clamp(1, 30) ?? 7;
        _isDaily = _intervalDays == 1;
      } else if (existing.instructions.toLowerCase().contains('weekly')) {
        _isDaily = false;
        _intervalDays = 7;
      } else {
        _isDaily = true;
        _intervalDays = 7;
      }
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
      _purpose,
      _dosage,
      _duration,
      _instructions,
      _catalogueQuery,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Searches the catalogue (through the screen's callback) and shows results.
  Future<void> _searchCatalogue() async {
    final query = _catalogueQuery.text.trim();
    if (query.length < 2) {
      setState(() => _searchMessage = 'Type at least 2 letters.');
      return;
    }
    setState(() {
      _searching = true;
      _searchMessage = null;
    });
    try {
      final results = await widget.onSearchCatalogue(query);
      if (!mounted) return;
      setState(() {
        _catalogueResults = results;
        _searchMessage = results.isEmpty
            ? 'Not found in catalogue. Check the spelling.'
            : null;
      });
    } catch (error) {
      if (mounted) setState(() => _searchMessage = error.toString());
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  /// The patient tapped a catalogue result: fill the form with its values.
  void _selectCatalogueEntry(CatalogueMedicine entry) {
    setState(() {
      _selectedCatalogue = entry;
      _catalogueResults = [];
      _name.text = entry.name;
      _generic.text = entry.generic;
      _strength.text = entry.strength;
      final form = entry.dosageForm.toLowerCase();
      _form = Medicine.forms.contains(form) ? form : '';
      _manualEntry = false;
    });
  }

  void _clearSelectedCatalogue() {
    setState(() {
      _selectedCatalogue = null;
      _name.clear();
      _generic.clear();
      _strength.clear();
      _form = '';
    });
  }

  /// Validates and returns the Medicine to the screen.
  void _onSavePressed() {
    if (!_isEditing && _selectedCatalogue == null && !_manualEntry) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please search and select a medicine from the catalogue.',
          ),
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_doses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one dose time.')),
      );
      return;
    }
    final catalogue = _selectedCatalogue ?? widget.existing?.catalogue;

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

    Navigator.pop(
      context,
      Medicine(
        id: widget.existing?.id,
        name: _name.text.trim(),
        genericName: _generic.text.trim(),
        strength: _strength.text.trim(),
        form: _form,
        purpose: _purpose.text.trim(),
        dosageAmount: _dosage.text.trim(),
        foodInstruction: _foodInstruction,
        instructions: finalInstructions,
        durationDays: int.tryParse(_duration.text.trim()),
        startDate: widget.existing?.startDate,
        reminderEnabled: _reminderEnabled,
        catalogue: catalogue,
        doses: _doses,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasSelectedMedicine =
        _isEditing || _selectedCatalogue != null || _manualEntry;

    return Padding(
      // Moves the sheet up when the keyboard opens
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
                // Drag handle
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

                // SECTION 1: Header with Close Button
                Row(
                  children: [
                    Text(
                      _isEditing ? 'Edit Medicine' : 'Add New Medicine',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // SECTION 2: Catalogue Search (when no medicine selected yet in Add mode)
                if (!_isEditing &&
                    _selectedCatalogue == null &&
                    !_manualEntry) ...[
                  ..._buildCatalogueSearch(),
                  TextButton(
                    onPressed: () => setState(() => _manualEntry = true),
                    child: const Text('Enter medicine manually'),
                  ),
                ],

                // SECTION 3: Selected Medicine Details Card (locked identity)
                if (hasSelectedMedicine) ...[
                  if (_manualEntry) ...[
                    _textField(
                      _name,
                      'Medicine name *',
                      required: true,
                      maxLength: 120,
                    ),
                    _textField(
                      _generic,
                      'Generic name (optional)',
                      maxLength: 120,
                    ),
                    _textField(
                      _strength,
                      'Strength (as prescribed)',
                      maxLength: 50,
                    ),
                    TextButton(
                      onPressed: () => setState(() => _manualEntry = false),
                      child: const Text('Search catalogue instead'),
                    ),
                  ] else
                    _buildSelectedMedicineCard(),

                  // SECTION 4: Schedule & Instructions
                  _textField(
                    _purpose,
                    'Purpose (e.g. Pain Relief & Fever)',
                    maxLength: 120,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _textField(
                          _dosage,
                          'Dosage * (e.g. 1 tablet)',
                          required: true,
                          maxLength: 50,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: _foodDropdown()),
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
                    onChanged: (doses) => setState(() => _doses = doses),
                  ),
                  const SizedBox(height: 12),
                  _textField(
                    _duration,
                    'Confirmed duration in days (blank if ongoing)',
                    number: true,
                  ),
                  _textField(
                    _instructions,
                    'Instructions (optional)',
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
                  const SizedBox(height: 12),

                  // SECTION 5: Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: _onSavePressed,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(
                            _isEditing ? 'Save Changes' : 'Add to Medication',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedMedicineCard() {
    final title = _isEditing
        ? _name.text
        : (_selectedCatalogue!.strength.isEmpty
              ? _selectedCatalogue!.name
              : '${_selectedCatalogue!.name} ${_selectedCatalogue!.strength}');
    final subtitle = _isEditing
        ? [
            _generic.text,
            _strength.text,
            _form.isNotEmpty
                ? (_form[0].toUpperCase() + _form.substring(1))
                : '',
          ].where((s) => s.isNotEmpty).join(' • ')
        : _selectedCatalogue!.details;

    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 16),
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
            child: const Icon(Icons.verified, color: green, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: const TextStyle(color: muted, fontSize: 13),
                  ),
              ],
            ),
          ),
          if (!_isEditing)
            TextButton(
              onPressed: _clearSelectedCatalogue,
              child: const Text('Change'),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildCatalogueSearch() {
    return [
      const Text(
        'Search Bangladesh Catalogue',
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
      const SizedBox(height: 4),
      const Text(
        'Search the catalogue by brand name, or enter a clinician-confirmed medicine manually:',
        style: TextStyle(color: muted, fontSize: 13),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _catalogueQuery,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _searchCatalogue(),
              decoration: InputDecoration(
                hintText: 'e.g. Napa, Seclo, Monas',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _catalogueQuery.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _catalogueQuery.clear();
                          setState(() {
                            _catalogueResults = [];
                            _searchMessage = null;
                          });
                        },
                      )
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _searching ? null : _searchCatalogue,
            child: const Text('Search'),
          ),
        ],
      ),
      if (_searching)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_searchMessage != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            _searchMessage!,
            style: const TextStyle(color: muted, fontSize: 13),
          ),
        )
      else if (_catalogueResults.isNotEmpty) ...[
        const SizedBox(height: 8),
        for (final entry in _catalogueResults)
          Card(
            margin: const EdgeInsets.only(top: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: mint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.medication_rounded,
                  color: green,
                  size: 22,
                ),
              ),
              title: Text(
                entry.strength.isEmpty
                    ? entry.name
                    : '${entry.name} ${entry.strength}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              subtitle: Text(
                entry.details,
                style: const TextStyle(fontSize: 12, color: muted),
              ),
              trailing: const Icon(Icons.add_circle_outline, color: green),
              onTap: () => _selectCatalogueEntry(entry),
            ),
          ),
      ] else ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, size: 18, color: muted),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Type a medicine name above (e.g. Napa, Seclo, Monas) to find it in the 21,700+ catalogue.',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
    ];
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    bool required = false,
    int? maxLength,
    bool number = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: label, counterText: ''),
        maxLength: maxLength,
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

  Widget _foodDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: _foodInstruction,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Food'),
        items: const [
          DropdownMenuItem(
            value: 'not_specified',
            child: Text('Not specified'),
          ),
          DropdownMenuItem(value: 'before_food', child: Text('Before food')),
          DropdownMenuItem(value: 'after_food', child: Text('After food')),
          DropdownMenuItem(value: 'with_food', child: Text('With food')),
        ],
        onChanged: (value) =>
            setState(() => _foodInstruction = value ?? 'not_specified'),
      ),
    );
  }
}
