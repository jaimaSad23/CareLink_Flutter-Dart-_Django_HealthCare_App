// ==================================================
// SCREEN (PAGE 1): Your Medication
// PURPOSE: Shows the patient's saved medicines; search, add, edit,
//          delete, reminder toggle; opens Upload Prescription (page 2).
// SECTIONS: 1 Header · 2 Search Bar · 3 Upload Prescription Button
//           4 Medicine List · 5 Add New Medicine Button
// WIDGETS: MedicineCard, DoseTimeTile, MedicineFormSheet, StateMessageView, CareLinkLogo
// API: MedicineApiService.fetchMedicines  → GET    /api/medication/medicines/
//      MedicineApiService.createMedicine  → POST   /api/medication/medicines/
//      MedicineApiService.updateMedicine  → PATCH  /api/medication/medicines/{id}/
//      MedicineApiService.deleteMedicine  → DELETE /api/medication/medicines/{id}/
//      MedicineApiService.searchCatalogue → GET    /api/medication/catalogue/search/
// ==================================================

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/theme/medication_feature_theme.dart';
import '../../../upload_prescription/presentation/pages/upload_prescription_page.dart';
import '../../domain/medicine.dart';
import '../../../../core/network/medication_api_client.dart';

import '../../data/medicine_api_service.dart';
import '../../data/reminder_service.dart';

import '../widgets/medicine_card.dart';
import '../widgets/medicine_form_sheet.dart';
import '../widgets/state_message_view.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/network/session_http.dart';

class MyMedicationPage extends StatefulWidget {
  const MyMedicationPage({super.key});

  @override
  State<MyMedicationPage> createState() => _MyMedicationPageState();
}

class _MyMedicationPageState extends State<MyMedicationPage> {
  final MedicineApiService _medicineApi = MedicineApiService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDelay;

  List<Medicine> _medicines = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadMedicines();
  }

  @override
  void dispose() {
    _searchDelay?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // ==================================================
  // DATA: Load / search
  // ==================================================

  /// Loads the patient's medicines from Django.
  /// CALLS: GET /api/medication/medicines/?search=<text>
  /// THEN: shows the list, or the empty / error state.
  Future<void> _loadMedicines() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final search = _searchController.text;
      final medicines = await _medicineApi.fetchMedicines(search: search);
      if (!mounted) return;
      setState(() => _medicines = medicines);
      // Keep phone reminders in sync with the full list (not a filtered search).
      if (search.trim().isEmpty) {
        final ready = await ReminderService.syncAll(medicines);
        if (!ready && medicines.any((m) => m.reminderEnabled)) {
          _showMessage(
            'Reminders could not be scheduled. Check notification permissions.',
          );
        }
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.message;
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Waits until the patient stops typing (400 ms), then searches on the server.
  void _onSearchChanged(String text) {
    _searchDelay?.cancel();
    _searchDelay = Timer(const Duration(milliseconds: 400), _loadMedicines);
  }

  // ==================================================
  // ACTIONS: Reminder / Add / Edit / Delete / Upload
  // ==================================================

  /// Set Reminder switch.
  /// CALLS: PATCH /api/medication/medicines/{id}/  SENDS: {"reminder_enabled": true|false}
  Future<void> _onReminderToggled(Medicine medicine, bool enabled) async {
    try {
      final updated = await _medicineApi.updateMedicine(medicine.id!, {
        'reminder_enabled': enabled,
      });
      _replaceInList(updated);
      final scheduled = await ReminderService.scheduleForMedicine(updated);
      _showMessage(
        !scheduled
            ? 'Preference saved; phone reminder unavailable.'
            : (enabled ? 'Reminder turned on' : 'Reminder turned off'),
      );
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  /// "Add New Medicine": opens the form sheet, checks for duplicate, then saves.
  /// CALLS: POST /api/medication/medicines/ or PATCH /api/medication/medicines/{id}/
  Future<void> _openAddMedicineSheet() async {
    final newMedicine = await MedicineFormSheet.show(
      context,
      onSearchCatalogue: _medicineApi.searchCatalogue,
    );
    if (newMedicine == null || !mounted) return; // sheet closed without saving

    // Check if a medicine with the same name already exists on the patient's list
    final existingDuplicate = _medicines.cast<Medicine?>().firstWhere(
      (m) =>
          m?.name.trim().toLowerCase() == newMedicine.name.trim().toLowerCase(),
      orElse: () => null,
    );

    if (existingDuplicate != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Duplicate Medicine Entry'),
          content: Text(
            'You already have "${existingDuplicate.name}" in your medication list. Are you sure you want to add another entry for it?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add Anyway'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;
    }

    try {
      final saved = await _medicineApi.createMedicine(newMedicine);
      if (!mounted) return;
      setState(
        () => _medicines = [
          ..._medicines,
          saved,
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      );
      final reminderOK = await ReminderService.scheduleForMedicine(saved);
      _showMessage(
        '${saved.name} added${reminderOK || !saved.reminderEnabled ? '' : '; phone reminder unavailable'}',
      );
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  /// "Edit Schedule" button or tapping a dose tile.
  /// CALLS: PATCH /api/medication/medicines/{id}/  SENDS: all editable fields (doses replaced)
  Future<void> _openEditMedicineSheet(Medicine medicine) async {
    final edited = await MedicineFormSheet.show(
      context,
      existing: medicine,
      onSearchCatalogue: _medicineApi.searchCatalogue,
    );
    if (edited == null) return;
    try {
      final updated = await _medicineApi.updateMedicine(
        medicine.id!,
        edited.toEditableJson(),
      );
      _replaceInList(updated);
      final reminderOK = await ReminderService.scheduleForMedicine(updated);
      _showMessage(
        '${updated.name} updated${reminderOK || !updated.reminderEnabled ? '' : '; phone reminder unavailable'}',
      );
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  /// "Remove": asks first, then removes the medicine.
  /// CALLS: DELETE /api/medication/medicines/{id}/
  Future<void> _confirmAndDeleteMedicine(Medicine medicine) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Remove ${medicine.name}?'),
        content: const Text(
          'This removes the medicine and its schedule from your list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove', style: TextStyle(color: danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _medicineApi.deleteMedicine(medicine.id!);
      await ReminderService.cancelForMedicine(medicine.id!);
      if (!mounted) return;
      setState(
        () =>
            _medicines = _medicines.where((m) => m.id != medicine.id).toList(),
      );
      _showMessage('${medicine.name} removed from your list');
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  /// Opens page 2. If medicines were saved there, it returns true and we reload.
  Future<void> _openUploadPrescription() async {
    final saved = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            const MedicationFeatureTheme(child: UploadPrescriptionPage()),
      ),
    );
    if (mounted && saved == true) _loadMedicines();
  }

  void _replaceInList(Medicine updated) {
    if (!mounted) return;
    setState(
      () => _medicines = [
        for (final m in _medicines) m.id == updated.id ? updated : m,
      ],
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ==================================================
  // UI
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // SECTION 1: Screen Header ("Your Medication" + CareLink logo)
      backgroundColor: Colors.transparent,
      appBar: CareLinkAppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: navy,
        scrolledUnderElevation: 0,
        titleSpacing: 4,
        title: const Text.rich(
          TextSpan(
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: navy,
            ),
            children: [
              TextSpan(text: 'Your '),
              TextSpan(
                text: 'Medication',
                style: TextStyle(color: green),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () {
            SessionHttp.invalidate();
            return _loadMedicines();
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              // SECTION 2: Medicine Search Bar
              TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: const InputDecoration(
                  hintText: 'Search your medicines...',
                  prefixIcon: Icon(Icons.search, color: green),
                ),
              ),
              const SizedBox(height: 12),

              // SECTION 3: Upload Prescription Button (opens page 2)
              FilledButton.icon(
                onPressed: _openUploadPrescription,
                icon: const Icon(Icons.document_scanner_outlined),
                label: const Text('Upload Prescription'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Use your clinician-confirmed schedule. Finite-course and non-daily reminders cover the next 30 days; reopen this page to refresh them.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
              const SizedBox(height: 12),

              // SECTION 4: Medicine List (loading / error / empty / list)
              ..._buildMedicineList(),

              // SECTION 5: Add New Medicine Button
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _openAddMedicineSheet,
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('Add New Medicine'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  foregroundColor: green,
                  side: const BorderSide(color: green),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMedicineList() {
    if (_isLoading && _medicines.isEmpty) {
      return const [
        StateMessageView.loading(message: 'Loading your medicines...'),
      ];
    }
    if (_errorMessage != null) {
      return [
        StateMessageView.error(
          message: _errorMessage!,
          onRetry: _loadMedicines,
        ),
      ];
    }
    if (_medicines.isEmpty) {
      return [
        StateMessageView.empty(
          message: _searchController.text.isEmpty
              ? 'No medicines yet.\nAdd one manually or upload a prescription.'
              : 'No medicines match "${_searchController.text}".',
        ),
      ];
    }
    final activeCount = _medicines.where((m) => m.isActive).length;
    return [
      Text(
        'ACTIVE MEDICATIONS ($activeCount)',
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: navy,
          letterSpacing: 0.5,
        ),
      ),
      const SizedBox(height: 10),
      for (final medicine in _medicines)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MedicineCard(
            key: ValueKey(medicine.id),
            medicine: medicine,
            onReminderChanged: (enabled) =>
                _onReminderToggled(medicine, enabled),
            onEdit: () => _openEditMedicineSheet(medicine),
            onDelete: () => _confirmAndDeleteMedicine(medicine),
          ),
        ),
    ];
  }
}
