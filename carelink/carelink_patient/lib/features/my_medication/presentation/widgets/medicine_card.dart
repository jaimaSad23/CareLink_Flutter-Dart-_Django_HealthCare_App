// ==================================================
// WIDGET: MedicineCard
// PURPOSE: One medicine on page 1 (design screenshot 1).
// SECTIONS: 1 Header (icon, name, reminder chip, ⋮ menu)
//           2 Schedule box (dose tiles)
//           3 Bottom row (Set Reminder switch, Edit Schedule button)
//           4 More details (expandable)
// DATA FLOW: The card only DISPLAYS a Medicine. Every tap is reported to
//            my_medicine_screen.dart through a callback; the screen calls the API.
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/medicine.dart';
import '../../domain/medicine_category.dart';
import 'dose_time_tile.dart';
import 'medicine_icon.dart';
import 'verification_badge.dart';

class MedicineCard extends StatefulWidget {
  final Medicine medicine;
  final ValueChanged<bool> onReminderChanged; // Set Reminder switch
  final VoidCallback
  onEdit; // ⋮ → Edit, Edit Schedule button, tapping a dose tile
  final VoidCallback onDelete; // ⋮ → Delete

  const MedicineCard({
    super.key,
    required this.medicine,
    required this.onReminderChanged,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<MedicineCard> createState() => _MedicineCardState();
}

class _MedicineCardState extends State<MedicineCard> {
  bool _showDetails = false;

  @override
  Widget build(BuildContext context) {
    final medicine = widget.medicine;
    final category = categoryForGeneric(medicine.genericName);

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
            // SECTION 1: Top Header Row (Icon, Name, Category Chip, Top-Right Delete Button)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MedicineIcon(form: medicine.form, category: category, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        medicine.displayName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: navy,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (medicine.subtitle.isNotEmpty)
                            Text(
                              medicine.subtitle,
                              style: const TextStyle(
                                color: muted,
                                fontSize: 13,
                              ),
                            ),
                          MedicineCategoryChip(category: category),
                        ],
                      ),
                    ],
                  ),
                ),
                // Top-right clean Delete button
                IconButton(
                  tooltip: 'Delete medicine',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFF9CA3AF),
                    size: 21,
                  ),
                  splashRadius: 18,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: widget.onDelete,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // SECTION 2: Schedule box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF3F4F6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Schedule',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          medicine.frequencyLabel,
                          style: const TextStyle(
                            color: green,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Flexible(
                        child: Text(
                          medicine.dosageSummary,
                          textAlign: TextAlign.end,
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final dose in medicine.doses)
                        DoseTimeTile(dose: dose, onTap: widget.onEdit),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // SECTION 3: Bottom row (Set Reminder switch + Edit Schedule button)
            Row(
              children: [
                Switch.adaptive(
                  value: medicine.reminderEnabled,
                  onChanged: widget.onReminderChanged,
                  activeTrackColor: green,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    medicine.reminderEnabled ? 'Reminder On' : 'Reminder Off',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: medicine.reminderEnabled ? green : muted,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                FilledButton.icon(
                  onPressed: widget.onEdit,
                  icon: const Icon(Icons.edit_calendar_outlined, size: 16),
                  label: const Text(
                    'Edit',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: mint,
                    foregroundColor: green,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),

            // SECTION 4: More details (expandable)
            TextButton.icon(
              onPressed: () => setState(() => _showDetails = !_showDetails),
              icon: Icon(_showDetails ? Icons.expand_less : Icons.expand_more),
              label: Text(_showDetails ? 'Hide details' : 'More details'),
            ),
            if (_showDetails) _MedicineDetails(medicine: medicine),
          ],
        ),
      ),
    );
  }
}

/// Extra information shown when "More details" is open.
class _MedicineDetails extends StatelessWidget {
  final Medicine medicine;
  const _MedicineDetails({required this.medicine});

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      if (medicine.form.isNotEmpty)
        ('Form', medicine.form[0].toUpperCase() + medicine.form.substring(1)),
      (
        'Duration',
        medicine.durationDays == null
            ? 'Ongoing'
            : '${medicine.durationDays} days',
      ),
      if (medicine.startDate != null) ('Started', medicine.startDate!),
      if (medicine.endDate != null) ('Ends', medicine.endDate!),
      if (medicine.instructions.isNotEmpty)
        ('Instructions', medicine.instructions),
      (
        'Added',
        medicine.source == 'prescription' ? 'From prescription' : 'Manually',
      ),
      if (medicine.extractedName.isNotEmpty &&
          medicine.extractedName != medicine.name)
        ('Read from prescription as', medicine.extractedName),
      if (medicine.catalogue != null)
        ('Catalogue match', medicine.catalogue!.details),
    ];
    return Padding(
      padding: const EdgeInsets.only(left: 8, right: 16, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 130,
                    child: Text(
                      label,
                      style: const TextStyle(color: muted, fontSize: 13),
                    ),
                  ),
                  Expanded(
                    child: Text(value, style: const TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ),
          VerificationBadge(status: medicine.verificationStatus),
        ],
      ),
    );
  }
}
