import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import '../utils/lab_formatters.dart';
import 'lab_panel.dart';

/// Shared recurring schedule selector for the lab details page and AI chat.
/// Weekday and Bangladesh-local time only; dates resolve at confirmation.
class LabSlotPicker extends StatelessWidget {
  const LabSlotPicker({
    super.key,
    required this.slotsFuture,
    required this.selectedWeekday,
    required this.selectedSlot,
    required this.onRetry,
    required this.onWeekdaySelected,
    required this.onSlotSelected,
    this.enabled = true,
    this.compact = false,
  });

  final Future<List<LabSlot>>? slotsFuture;
  final int? selectedWeekday;
  final LabSlot? selectedSlot;
  final VoidCallback onRetry;
  final ValueChanged<int> onWeekdaySelected;
  final ValueChanged<LabSlot> onSlotSelected;
  final bool enabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final content = FutureBuilder<List<LabSlot>>(
      future: slotsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          );
        }
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Could not load schedules.'),
              TextButton(
                onPressed: enabled ? onRetry : null,
                child: const Text('Retry schedules'),
              ),
            ],
          );
        }
        return LabWeeklyChoices(
          slots: snapshot.data ?? const <LabSlot>[],
          selectedWeekday: selectedWeekday,
          selectedSlot: selectedSlot,
          onWeekdaySelected: onWeekdaySelected,
          onSlotSelected: onSlotSelected,
          enabled: enabled,
          compact: compact,
        );
      },
    );
    return compact ? content : LabPanel(child: content);
  }
}

/// Used by the main lab page and both AI scheduling paths.
class LabWeeklyChoices extends StatelessWidget {
  const LabWeeklyChoices({super.key, required this.slots, required this.selectedWeekday,
    required this.selectedSlot, required this.onWeekdaySelected, required this.onSlotSelected,
    this.enabled = true, this.compact = false});
  final List<LabSlot> slots;
  final int? selectedWeekday;
  final LabSlot? selectedSlot;
  final ValueChanged<int> onWeekdaySelected;
  final ValueChanged<LabSlot> onSlotSelected;
  final bool enabled, compact;
  // The database uses ISO weekdays: Monday=1, Sunday=7.
  static const _week = [7, 1, 2, 3, 4, 5, 6];

  Widget _choice({
    required String label,
    required bool selected,
    required VoidCallback? onTap,
  }) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: onTap == null ? null : (_) => onTap(),
    showCheckmark: false,
    selectedColor: deepMint,
    backgroundColor: const Color(0xE5EAF9F1),
    disabledColor: const Color(0xFFE8EFEB),
    labelStyle: TextStyle(
      color: onTap == null
          ? muted.withValues(alpha: .65)
          : selected
          ? Colors.white
          : navy,
      fontSize: compact ? 12 : 13,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    side: BorderSide(color: selected ? deepMint : cardBorder),
    visualDensity: VisualDensity.compact,
  );

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) {
      return const Text('No available weekly times for this center.');
    }
    final days = slots.map((slot) => slot.dayOfWeek).toSet();
    final daySlots =
        slots.where((s) => s.dayOfWeek == selectedWeekday).toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose a weekday',
          style: TextStyle(color: navy, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final day in _week)
              _choice(
                label: labWeekday(day),
                selected: selectedWeekday == day,
                onTap: enabled && days.contains(day)
                    ? () => onWeekdaySelected(day)
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Choose a time (Bangladesh time)',
          style: TextStyle(color: navy, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        if (selectedWeekday == null)
          const Text(
            'Select an available weekday first.',
            style: TextStyle(color: muted),
          )
        else if (daySlots.isEmpty)
          const Text(
            'No times available on this weekday.',
            style: TextStyle(color: muted),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final slot in daySlots)
                _choice(
                  label: labScheduleTime(slot.startTime),
                  selected: selectedSlot?.id == slot.id,
                  onTap: enabled ? () => onSlotSelected(slot) : null,
                ),
            ],
          ),
        const SizedBox(height: 8),
        const Text(
          'The next date is calculated when you confirm this selection.',
          style: TextStyle(color: muted, fontSize: 12, height: 1.35),
        ),
      ],
    );
  }
}
