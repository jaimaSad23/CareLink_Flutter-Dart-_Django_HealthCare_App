import 'package:flutter/material.dart';

import '../../domain/chat_message.dart';
import '../../../../core/theme/carelink_colors.dart';

class PrescriptionMedicineCard extends StatelessWidget {
  final MedicineItem medicine;

  final bool? selected;
  final ValueChanged<bool?>? onSelected;

  const PrescriptionMedicineCard({
    super.key,
    required this.medicine,
    this.selected,
    this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Medicine Capsule Icon
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: mint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.medication_rounded, color: green, size: 20),
          ),
          const SizedBox(width: 12),
          // Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medicine.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: navy,
                  ),
                ),
                if (medicine.purpose.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    medicine.purpose,
                    style: const TextStyle(
                      fontSize: 12,
                      color: green,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (medicine.dosage.isNotEmpty)
                      _buildChip(
                        Icons.schedule_rounded,
                        'Recorded dose: ${medicine.dosage}',
                        mint,
                        navy,
                      ),
                    if (medicine.frequency.isNotEmpty)
                      _buildChip(
                        Icons.repeat_rounded,
                        medicine.frequency,
                        mint,
                        green,
                      ),
                    if (medicine.duration.isNotEmpty)
                      _buildChip(
                        Icons.calendar_today_outlined,
                        'Duration: ${medicine.duration}',
                        mint,
                        navy,
                      ),
                    if (medicine.writtenQuantity.isNotEmpty)
                      _buildChip(
                        Icons.inventory_2_outlined,
                        'Written quantity: ${medicine.writtenQuantity}',
                        mint,
                        navy,
                      ),
                    if (medicine.mealTiming.isNotEmpty)
                      _buildChip(
                        Icons.restaurant_rounded,
                        medicine.mealTiming,
                        mint,
                        navy,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (selected != null)
            Checkbox(
              value: selected!,
              onChanged: onSelected,
              activeColor: green,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  Widget _buildChip(
    IconData icon,
    String label,
    Color bgColor,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: textColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
