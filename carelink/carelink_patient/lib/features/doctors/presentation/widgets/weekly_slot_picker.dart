import 'package:flutter/material.dart';

import '../../domain/doctor_slot.dart';
import '../../data/doctor_slot_service.dart';

/// A reusable weekday / time / mode selector with state controlled by the page.
class WeeklySlotPicker extends StatelessWidget {
  const WeeklySlotPicker({
    super.key,
    required this.slots,
    required this.selectedDay,
    required this.selectedMode,
    required this.selectedSlotId,
    required this.onDayChanged,
    required this.onModeChanged,
    required this.onSlotChanged,
  });

  final List<DoctorSlot> slots;
  final String? selectedDay;
  final String selectedMode;
  final int? selectedSlotId;
  final ValueChanged<String> onDayChanged;
  final ValueChanged<String> onModeChanged;
  final ValueChanged<int> onSlotChanged;

  static const green = Color(0xFF006B59);
  static const navy = Color(0xFF10183E);

  String timeLabel(String value) {
    final parts = value.split(':');
    final hour = int.tryParse(parts.first) ?? 0;
    final minutes = parts.length > 1 ? parts[1] : '00';
    return '${hour % 12 == 0 ? 12 : hour % 12}:$minutes ${hour >= 12 ? 'PM' : 'AM'}';
  }

  Widget section(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: navy,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final daySet = slots.map((s) => s.dayOfWeek).toSet();
    final days = DoctorSlotService.weekdays.where(daySet.contains).toList();
    final times = slots
        .where(
          (s) =>
              s.dayOfWeek == selectedDay && s.consultationType == selectedMode,
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        section('Available Weekly Slots'),
        if (days.isEmpty)
          const Text('No weekly slots are currently available.')
        else
          SizedBox(
            height: 49,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: days.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final day = days[index];
                return ChoiceChip(
                  label: Text(day),
                  selected: day == selectedDay,
                  selectedColor: green,
                  labelStyle: TextStyle(
                    color: day == selectedDay ? Colors.white : navy,
                  ),
                  onSelected: (_) => onDayChanged(day),
                );
              },
            ),
          ),
        const SizedBox(height: 16),
        if (times.isEmpty && days.isNotEmpty)
          const Text('No times for this mode on the selected day.')
        else
          Wrap(
            spacing: 8,
            runSpacing: 7,
            children: [
              for (final slot in times)
                ChoiceChip(
                  label: Text(timeLabel(slot.startTime)),
                  selected: slot.id == selectedSlotId,
                  selectedColor: green,
                  labelStyle: TextStyle(
                    color: slot.id == selectedSlotId ? Colors.white : navy,
                  ),
                  onSelected: (_) => onSlotChanged(slot.id),
                ),
            ],
          ),
        const SizedBox(height: 24),
        section('Consultation Mode'),
        Row(
          children: [
            for (final mode in ['video', 'physical']) ...[
              if (mode == 'physical') const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onModeChanged(mode),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: selectedMode == mode
                        ? const Color(0xFFE4F9F0)
                        : Colors.white,
                    foregroundColor: green,
                    side: BorderSide(
                      color: selectedMode == mode
                          ? green
                          : const Color(0xFFE3EAEA),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  icon: Icon(
                    mode == 'video'
                        ? Icons.videocam_rounded
                        : Icons.apartment_rounded,
                  ),
                  label: Text(
                    mode == 'video' ? 'Video Call' : 'Physical Visit',
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
