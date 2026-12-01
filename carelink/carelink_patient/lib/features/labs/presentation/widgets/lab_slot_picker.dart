import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import 'lab_panel.dart';
import 'lab_error.dart';
import '../utils/lab_formatters.dart';

class LabSlotPicker extends StatelessWidget {
  const LabSlotPicker({
    super.key,
    required this.slotsFuture,
    required this.selectedDate,
    required this.selectedSlot,
    required this.onRetry,
    required this.onDateSelected,
    required this.onSlotSelected,
  });

  final Future<List<LabSlot>>? slotsFuture;
  final DateTime? selectedDate;
  final LabSlot? selectedSlot;
  final VoidCallback onRetry;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<LabSlot> onSlotSelected;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LabSlot>>(
      future: slotsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError)
          return LabError(
            message: snapshot.error.toString(),
            retry: onRetry,
          );
        final slots = snapshot.data!;
        if (slots.isEmpty)
          return const LabPanel(
            child: Text(
              'No future slots available for this center.',
            ),
          );
        final days = slots.map(labSlotDate).toSet().toList();
        return LabPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select date (Bangladesh time)',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final date in days)
                    ChoiceChip(
                      label: Text(
                        MaterialLocalizations.of(context)
                            .formatMediumDate(date),
                      ),
                      selected: selectedDate == date,
                      selectedColor: mint,
                      onSelected: (_) => onDateSelected(date),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Select time',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 6),
              if (selectedDate == null)
                const Text('Choose a date to see times.')
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final slot in slots.where(
                      (slot) => labSlotDate(slot) == selectedDate,
                    ))
                      ChoiceChip(
                        label: Text(labTime(context, slot.startsAt)),
                        selected: selectedSlot?.id == slot.id,
                        selectedColor: mint,
                        onSelected: (_) => onSlotSelected(slot),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
