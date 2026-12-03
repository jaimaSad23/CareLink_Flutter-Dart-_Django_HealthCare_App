// ==================================================
// WIDGET: ExtractedMedicineCard
// PURPOSE: One AI-extracted medicine in the "Medicine List" on page 2.
//          Spacious, clean, well-organized card layout.
//          Medicine name and strength are NEVER truncated.
//          Sections:
//          1. Header: Checkbox, MedicineIcon, Full Name & Strength,
//             Generic & Category Chip, Review status badge & Chevron.
//          2. Verification: Bangladesh catalogue match / alternative tags.
//          3. Schedule Box: Dosage, Duration, Repeat frequency, and
//             Morning / Noon / Night dose chips in one row.
// DATA FLOW: display only. Ticking → onSelectedChanged, tapping → onTap
//            (upload_prescription_screen.dart opens the edit sheet).
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../my_medication/domain/medicine.dart';
import '../../../my_medication/domain/medicine_category.dart';
import '../../domain/prescription_analysis.dart';
import '../../../my_medication/presentation/widgets/medicine_icon.dart';
import '../../../my_medication/presentation/widgets/verification_badge.dart';

class ExtractedMedicineCard extends StatelessWidget {
  final ReviewedMedicine medicine;
  final ValueChanged<bool> onSelectedChanged;
  final VoidCallback onTap;

  const ExtractedMedicineCard({
    super.key,
    required this.medicine,
    required this.onSelectedChanged,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final extracted = medicine.extracted;
    final timesTaken = medicine.doses.map((dose) => dose.timeOfDay).toSet();
    final nameChanged =
        extracted.name != null && extracted.name != medicine.name;
    final food = Medicine.foodInstructionLabels[medicine.foodInstruction];

    // Identify effective generic & dosage form (preference: edited > selected suggestion > extracted AI reading)
    final effectiveGeneric = medicine.genericName.isNotEmpty
        ? medicine.genericName
        : (medicine.selectedSuggestion?.generic ?? '');
    final effectiveForm = medicine.form.isNotEmpty
        ? medicine.form
        : (medicine.selectedSuggestion?.dosageForm ?? extracted.form ?? '');
    final category = categoryForGeneric(effectiveGeneric);

    final freqMatch = RegExp(
      r'every\s+(\d+)\s+days?',
      caseSensitive: false,
    ).firstMatch(medicine.instructions);
    final frequencyLabel = freqMatch != null
        ? (freqMatch.group(1) == '7'
              ? 'Weekly'
              : (freqMatch.group(1) == '14'
                    ? 'Bi-weekly'
                    : (freqMatch.group(1) == '30'
                          ? 'Monthly'
                          : 'Every ${freqMatch.group(1)} days')))
        : (medicine.instructions.toLowerCase().contains('weekly')
              ? 'Weekly'
              : 'Daily');

    final displayName = medicine.name.isEmpty
        ? 'Name unreadable'
        : [
            medicine.name,
            medicine.strength,
          ].where((s) => s.isNotEmpty).join(' ');

    final subtitleParts = [
      effectiveGeneric,
      effectiveForm,
    ].where((s) => s.isNotEmpty).join(' • ');

    final dosageText = medicine.dosageAmount.isEmpty
        ? '—'
        : (food == null
              ? medicine.dosageAmount
              : '${medicine.dosageAmount} ($food)');
    final durationText = medicine.durationDays == null
        ? 'Not stated'
        : '${medicine.durationDays} days';

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
      ),
      color: Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // SECTION 1: Top Header Row (Checkbox, Icon, Full Name & Strength, Review Status)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        value: medicine.selected,
                        onChanged: (value) => onSelectedChanged(value ?? false),
                        activeColor: green,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  MedicineIcon(
                    form: effectiveForm,
                    category: category,
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  // Name and strength NEVER truncated: full width column with wrapping
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: navy,
                            letterSpacing: -0.2,
                            height: 1.25,
                          ),
                          softWrap: true,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (subtitleParts.isNotEmpty)
                              Text(
                                subtitleParts,
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 12.5,
                                ),
                              ),
                            MedicineCategoryChip(category: category),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: medicine.reviewed
                              ? mint
                              : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          medicine.reviewed ? 'Reviewed ✓' : 'Needs Review',
                          style: TextStyle(
                            color: medicine.reviewed
                                ? green
                                : const Color(0xFFB45309),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: muted,
                        size: 20,
                      ),
                    ],
                  ),
                ],
              ),

              // SECTION 2: Catalogue Verification Badge & Original Name Note
              const SizedBox(height: 10),
              VerificationBadge(
                status: extracted.verification.status,
                reason: extracted.verification.reason,
              ),

              if (nameChanged) ...[
                const SizedBox(height: 4),
                Text(
                  'Original prescription text: "${extracted.name}"',
                  style: const TextStyle(
                    color: muted,
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // SECTION 3: Structured Schedule Box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEEF2F6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Dosage & Duration Row
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_month_outlined,
                                size: 15,
                                color: muted,
                              ),
                              const SizedBox(width: 5),
                              const Text(
                                'Dosage: ',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                              Expanded(
                                child: Text(
                                  dosageText,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: navy,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 15,
                              color: muted,
                            ),
                            const SizedBox(width: 5),
                            const Text(
                              'Duration: ',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                            Text(
                              durationText,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: navy,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Repeat Frequency Row
                    Row(
                      children: [
                        const Icon(
                          Icons.event_repeat_rounded,
                          size: 15,
                          color: muted,
                        ),
                        const SizedBox(width: 5),
                        const Text(
                          'Repeat: ',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                        Text(
                          frequencyLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: navy,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0xFFE5E7EB),
                    ),
                    const SizedBox(height: 10),

                    // Morning / Noon / Night Chips in one clean row
                    Row(
                      children: [
                        for (final time in ['morning', 'noon', 'night'])
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: timesTaken.contains(time)
                                    ? mint
                                    : const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: timesTaken.contains(time)
                                      ? green.withValues(alpha: 0.3)
                                      : Colors.transparent,
                                ),
                              ),
                              child: Text(
                                time[0].toUpperCase() + time.substring(1),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: timesTaken.contains(time)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: timesTaken.contains(time)
                                      ? green
                                      : muted,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // SECTION 4: Tap to review prompt if unreviewed
              if (!medicine.reviewed) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: mint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.touch_app_outlined, size: 14, color: danger),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Tap to review, adjust dosage, or confirm catalogue match.',
                          style: TextStyle(
                            color: danger,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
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
      ),
    );
  }
}
