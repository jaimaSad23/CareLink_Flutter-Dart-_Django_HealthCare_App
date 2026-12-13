// ==================================================
// SCREEN (PAGE 2): Upload Prescription
// PURPOSE: Take/pick a prescription photo, send it for AI analysis,
//          review & correct the extracted medicines, and save the
//          selected ones to the patient's list. Opened from page 1.
// SECTIONS: 1 Header · 2 Upload Options (Hero Card) · 3 Uploaded File & Preview
//           4 AI Analysis Status & Patient Vitals · 5 Extracted Medicine List · 6 Save Bar
// WIDGETS: ExtractedMedicineCard, ExtractedMedicineEditSheet, PatientVitalsRow,
//          VerificationBadge, CareLinkLogo
// API: PrescriptionApiService.analyzePrescription → POST   /api/medication/prescriptions/analyze/
//      PrescriptionApiService.confirmMedicines    → POST   /api/medication/prescriptions/{id}/confirm/
//      PrescriptionApiService.deletePrescription  → DELETE /api/medication/prescriptions/{id}/
// ==================================================

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/prescription_analysis.dart';
import '../../../../core/network/medication_api_client.dart';
import '../../../my_medication/data/medicine_api_service.dart';
import '../../data/prescription_api_service.dart';
import '../../../my_medication/data/reminder_service.dart';

import '../widgets/extracted_medicine_card.dart';
import '../widgets/extracted_medicine_edit_sheet.dart';
import '../widgets/patient_vitals_row.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

class UploadPrescriptionPage extends StatefulWidget {
  final List<String> existingMedicineNames;

  const UploadPrescriptionPage({
    super.key,
    this.existingMedicineNames = const [],
  });

  @override
  State<UploadPrescriptionPage> createState() => _UploadPrescriptionPageState();
}

class _UploadPrescriptionPageState extends State<UploadPrescriptionPage> {
  final PrescriptionApiService _prescriptionApi = PrescriptionApiService();
  final ImagePicker _imagePicker = ImagePicker();

  File? _image; // the selected photo
  int _imageSizeBytes = 0;
  PrescriptionAnalysis? _analysis; // AI result (null until analysed)
  List<ReviewedMedicine> _reviewedMedicines = []; // patient's editable copies
  List<String> _existingNames = [];
  bool _isAnalyzing = false;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _existingNames = List.from(widget.existingMedicineNames);
    if (_existingNames.isEmpty) {
      _loadExistingMedicines();
    }
  }

  Future<void> _loadExistingMedicines() async {
    try {
      final meds = await MedicineApiService().fetchMedicines();
      if (mounted) {
        setState(() => _existingNames = meds.map((m) => m.name).toList());
      }
    } catch (_) {}
  }

  List<ReviewedMedicine> get _selectedMedicines =>
      _reviewedMedicines.where((m) => m.selected).toList();

  /// Save is allowed only if something is ticked and every ticked medicine is reviewed and complete.
  bool get _canSave =>
      !_isSaving &&
      _selectedMedicines.isNotEmpty &&
      _selectedMedicines.every((m) => m.isReadyToSave);

  // ==================================================
  // STEP 1: Choose an image
  // ==================================================

  Future<void> _takePhoto() => _pickImage(ImageSource.camera);

  Future<void> _pickFromGallery() => _pickImage(ImageSource.gallery);

  /// Opens the camera/gallery. Photos are resized (max 2000 px, 85% quality)
  /// so they are small enough to upload but still readable.
  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 2000,
        imageQuality: 85,
      );
      if (picked == null) return; // patient cancelled
      final file = File(picked.path);
      final size = await file.length();
      await _discardServerAnalysis(); // a new photo replaces any previous analysis
      if (!mounted) return;
      setState(() {
        _image = file;
        _imageSizeBytes = size;
        _analysis = null;
        _reviewedMedicines = [];
        _errorMessage = size > (5 * 1024 * 1024)
            ? 'This image is larger than 5 MB. Please choose a smaller one.'
            : null;
      });
    } catch (error) {
      _showMessage(
        source == ImageSource.camera
            ? 'Camera is not available on this device. Use "Upload Document" instead.'
            : 'Could not open your photos.',
      );
    }
  }

  // ==================================================
  // STEP 2: Analyse
  // ==================================================

  /// Sends the photo to Django, which asks Gemini and checks the catalogue.
  /// CALLS: POST /api/medication/prescriptions/analyze/ (multipart "image")
  /// RECEIVES: PrescriptionAnalysis. Nothing is saved as medicines yet.
  Future<void> _analyzePrescription() async {
    if (_image == null || _imageSizeBytes > (5 * 1024 * 1024)) return;
    setState(() {
      _isAnalyzing = true;
      _errorMessage = null;
    });
    try {
      final analysis = await _prescriptionApi.analyzePrescription(_image!);
      if (!mounted) return;
      setState(() {
        _analysis = analysis;
        _reviewedMedicines = analysis.medicines
            .map(ReviewedMedicine.fromExtracted)
            .toList();
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  // ==================================================
  // STEP 3: Review
  // ==================================================

  /// Checkbox. A medicine that needs review must be checked in the sheet first.
  Future<void> _onMedicineTicked(
    ReviewedMedicine medicine,
    bool selected,
  ) async {
    if (selected && !medicine.reviewed) {
      await _openEditSheet(
        medicine,
      ); // the sheet ticks it when "I've checked this" is pressed
      return;
    }
    setState(() => medicine.selected = selected);
  }

  Future<void> _openEditSheet(ReviewedMedicine medicine) async {
    await ExtractedMedicineEditSheet.show(context, medicine);
    if (mounted) setState(() {}); // show the patient's corrections
  }

  // ==================================================
  // STEP 4: Save
  // ==================================================

  /// "Save to my Medication": saves the ticked, reviewed medicines.
  /// CALLS: POST /api/medication/prescriptions/{id}/confirm/
  /// THEN: schedules reminders and returns to page 1 (which reloads).
  Future<void> _saveSelectedMedicines() async {
    if (!_canSave || _analysis == null) return;

    // Check for duplicate medicines already present in the patient's list
    final existingSet = _existingNames
        .map((n) => n.trim().toLowerCase())
        .toSet();
    final duplicates = _selectedMedicines
        .where((m) => existingSet.contains(m.name.trim().toLowerCase()))
        .map((m) => m.name)
        .toSet()
        .toList();

    if (duplicates.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Duplicate Medicine Entry'),
          content: Text(
            duplicates.length == 1
                ? 'You already have "${duplicates.first}" in your medication list. Are you sure you want to add another entry for it?'
                : 'The following medicines are already in your medication list:\n\n• ${duplicates.join("\n• ")}\n\nAre you sure you want to add them as new entries?',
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

    if (!mounted) return;
    setState(() => _isSaving = true);
    try {
      final saved = await _prescriptionApi.confirmMedicines(
        _analysis!.prescriptionId,
        _selectedMedicines,
      );
      var remindersOK = true;
      for (final medicine in saved) {
        if (medicine.reminderEnabled &&
            !await ReminderService.scheduleForMedicine(medicine))
          remindersOK = false;
      }
      if (!mounted) return;
      _showMessage(
        '${saved.length} medicine(s) saved${remindersOK ? '' : '; some phone reminders unavailable'}',
      );
      Navigator.pop(context, true);
    } on ApiException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ==================================================
  // Delete / reset
  // ==================================================

  /// Bin icon: removes the photo (and its analysis on the server, if any).
  /// CALLS: DELETE /api/medication/prescriptions/{id}/
  Future<void> _deletePrescription() async {
    try {
      if (_analysis != null)
        await _prescriptionApi.deletePrescription(_analysis!.prescriptionId);
      if (!mounted) return;
      setState(() {
        _image = null;
        _analysis = null;
        _reviewedMedicines = [];
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      _showMessage(error.message);
    }
  }

  /// Quietly deletes an analysis that was never saved (when a new photo is chosen).
  Future<void> _discardServerAnalysis() async {
    if (_analysis == null) return;
    try {
      await _prescriptionApi.deletePrescription(_analysis!.prescriptionId);
    } on ApiException {
      // Not important: the patient can still continue with the new photo.
    }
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
      backgroundColor: Colors.transparent,
      // SECTION 1: Header
      appBar: CareLinkAppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: navy,
        scrolledUnderElevation: 0,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: navy,
          ),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Upload Prescription',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: navy,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const Text(
              'Do not upload private prescriptions on a shared installation. Images are sent to Gemini; reviewed text is saved to Supabase. Verify all details with a clinician or pharmacist.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            _buildHeroCard(),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              _buildError(),
            ],
            if (_image != null) ...[
              const SizedBox(height: 16),
              _buildUploadedFile(),
            ],
            if (_isAnalyzing || _analysis != null) ...[
              const SizedBox(height: 16),
              _buildAnalysisStatus(),
            ],
            if (_analysis != null) ...[
              const SizedBox(height: 16),
              ..._buildMedicineList(),
            ],
          ],
        ),
      ),
      // SECTION 6: Save Bar
      bottomNavigationBar: _analysis != null && _reviewedMedicines.isNotEmpty
          ? _buildSaveBar()
          : null,
    );
  }

  // SECTION 2: Hero Card (matching reference design)
  Widget _buildHeroCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Upload Your Prescription',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: navy,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Take a photo or upload a PDF of your prescription for instant AI-powered analysis.',
                        style: TextStyle(
                          color: muted,
                          fontSize: 12.5,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const _PrescriptionIllustration(),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _optionTile(
                    icon: Icons.camera_alt_outlined,
                    title: 'Take a Photo',
                    subtitle: 'Capture clear photo',
                    onTap: _takePhoto,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _optionTile(
                    icon: Icons.description_outlined,
                    title: 'Upload Document',
                    subtitle: 'PDF, JPG or PNG',
                    onTap: _pickFromGallery,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _optionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: _isAnalyzing ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: mint,
              child: Icon(icon, color: green, size: 18),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 10.5,
                      height: 1.15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const CircleAvatar(
              radius: 10,
              backgroundColor: green,
              child: Icon(
                Icons.chevron_right_rounded,
                size: 14,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // SECTION 3: Uploaded File & Preview
  Widget _buildUploadedFile() {
    final sizeMb = (_imageSizeBytes / (1024 * 1024)).toStringAsFixed(1);
    final analysed = _analysis != null;
    final ext = _image!.path.split('.').last.toUpperCase();
    final filename =
        _analysis?.originalFilename ?? _image!.path.split('/').last;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Uploaded File',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: navy,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
          ),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        _image!,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            filename,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: navy,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$sizeMb MB • $ext',
                            style: const TextStyle(color: muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    if (analysed) ...[
                      const _StatusChip(label: 'Scan Completed'),
                      const SizedBox(width: 8),
                    ],
                    InkWell(
                      onTap: _isAnalyzing ? null : _deletePrescription,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: danger,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!analysed) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      _image!,
                      height: 240,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed:
                        _isAnalyzing || _imageSizeBytes > (5 * 1024 * 1024)
                        ? null
                        : _analyzePrescription,
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: const Text(
                      'Analyse Prescription',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: green,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_errorMessage!, style: const TextStyle(color: danger)),
          ),
          if (_image != null &&
              _analysis == null &&
              _imageSizeBytes <= (5 * 1024 * 1024))
            TextButton(
              onPressed: _analyzePrescription,
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }

  // SECTION 4: AI Analysis Status & Patient Vitals (compact, integrated)
  Widget _buildAnalysisStatus() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: _isAnalyzing
            ? const Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'Extracting medicines & vitals with Gemini AI...\nPlease wait a moment.',
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.document_scanner_outlined,
                          color: green,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AI Prescription Analysis',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: navy,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              "We've analyzed your prescription and successfully extracted key information.",
                              style: TextStyle(
                                color: muted,
                                fontSize: 11.5,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const _StatusChip(label: 'Completed'),
                    ],
                  ),
                  if (_analysis != null && !_analysis!.vitals.isEmpty) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'Patient Vitals (from prescription)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    PatientVitalsRow(vitals: _analysis!.vitals),
                  ],
                  if (_analysis != null && _analysis!.warnings.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (final warning in _analysis!.warnings)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline,
                              size: 14,
                              color: danger,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                warning,
                                style: const TextStyle(
                                  color: danger,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
      ),
    );
  }

  // SECTION 5: Extracted Medicine List
  List<Widget> _buildMedicineList() {
    if (_reviewedMedicines.isEmpty) {
      return [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
          ),
          color: Colors.white,
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'No medicines were found in this image. Try a clearer photo, or add medicines manually on the previous page.',
              style: TextStyle(color: muted),
            ),
          ),
        ),
      ];
    }

    final reviewedCount = _reviewedMedicines.where((m) => m.reviewed).length;

    return [
      Row(
        children: [
          Expanded(
            child: Text(
              'Medicine List (${_reviewedMedicines.length})',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: navy,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: reviewedCount == _reviewedMedicines.length
                  ? mint
                  : const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$reviewedCount of ${_reviewedMedicines.length} reviewed',
              style: TextStyle(
                color: reviewedCount == _reviewedMedicines.length
                    ? green
                    : const Color(0xFFB45309),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      const Text(
        'Review and confirm each medicine before adding to your medication.',
        style: TextStyle(color: muted, fontSize: 12),
      ),
      const SizedBox(height: 10),
      for (final medicine in _reviewedMedicines)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ExtractedMedicineCard(
            medicine: medicine,
            onSelectedChanged: (selected) =>
                _onMedicineTicked(medicine, selected),
            onTap: () => _openEditSheet(medicine),
          ),
        ),
    ];
  }

  // SECTION 6: Save Bar
  Widget _buildSaveBar() {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          color: mintSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 10,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: Row(
          children: [
            Flexible(
              child: Text(
                '${_selectedMedicines.length} Items Selected',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: navy,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(height: 24, width: 1, color: const Color(0xFFE5E7EB)),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _canSave ? _saveSelectedMedicines : null,
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.bookmark_border_rounded, size: 18),
                    const SizedBox(width: 6),
                    const Flexible(
                      child: Text(
                        'Save to My Medication',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small green "Completed" / "Scan Completed" chip.
class _StatusChip extends StatelessWidget {
  final String label;
  const _StatusChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: mint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_rounded, color: green, size: 14),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: green,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rx prescription document illustration for the Hero Card.
class _PrescriptionIllustration extends StatelessWidget {
  const _PrescriptionIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      height: 82,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // Soft circular glow background
          Positioned(
            right: 2,
            top: 2,
            child: Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0xFFCCFBF1), Color(0x00CCFBF1)],
                ),
              ),
            ),
          ),
          // Rx Paper
          Transform.rotate(
            angle: 0.05,
            child: Container(
              width: 52,
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: mintSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFD1D5DB), width: 1),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 6,
                    offset: Offset(2, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '℞',
                    style: TextStyle(
                      color: green,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 3,
                    width: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 3,
                    width: 24,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 3,
                    width: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 3,
                    width: 20,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Circular Teal "+" badge
          Positioned(
            right: 0,
            bottom: 4,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: green,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x20000000),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
