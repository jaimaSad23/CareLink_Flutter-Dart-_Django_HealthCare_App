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
    required this.selectedWeekday,
    required this.selectedSlot,
    required this.onRetry,
    required this.onWeekdaySelected,
    required this.onSlotSelected,
  });

  final Future<List<LabSlot>>? slotsFuture;
  final int? selectedWeekday;
  final LabSlot? selectedSlot;
  final VoidCallback onRetry;
  final ValueChanged<int> onWeekdaySelected;
  final ValueChanged<LabSlot> onSlotSelected;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LabSlot>>(
      future: slotsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return LabError(
            message: snapshot.error.toString(),
            retry: onRetry,
          );
        }
        final slots = snapshot.data!;
        if (slots.isEmpty) {
          return const LabPanel(
            child: Text('No available times for this center.'),
          );
        }
        final days = slots.map((slot) => slot.dayOfWeek).toSet().toList()..sort();
        return LabPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select day',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final day in days)
                    ChoiceChip(
                      label: Text(labWeekday(day)),
                      selected: selectedWeekday == day,
                      selectedColor: mint,
                      onSelected: (_) => onWeekdaySelected(day),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Select time (Bangladesh time)',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 6),
              if (selectedWeekday == null)
                const Text('Choose a day to see available times.')
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final slot in slots.where(
                      (slot) => slot.dayOfWeek == selectedWeekday,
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
