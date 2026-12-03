// ==================================================
// WIDGET: DoseTimesEditor
// PURPOSE: Edits a list of dose times. Shared by both bottom sheets
//          (medicine_form_sheet.dart and extracted_medicine_edit_sheet.dart).
//   - quick buttons: + Morning / + Noon / + Night (default times)
//   - "+ Custom time" opens the clock picker
//   - tap a time to change it, ✕ to remove it
// DATA FLOW: holds no data itself; every change is sent back through onChanged.
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/dose_schedule.dart';
import 'dose_time_tile.dart';

class DoseTimesEditor extends StatelessWidget {
  final List<DoseSchedule> doses;
  final ValueChanged<List<DoseSchedule>> onChanged;
  final bool highlightAsUnclear; // true when the AI couldn't read the times

  const DoseTimesEditor({
    super.key,
    required this.doses,
    required this.onChanged,
    this.highlightAsUnclear = false,
  });

  static const int maxDoses = 6;

  /// Adds a dose if that clock time isn't already in the list; keeps the list sorted.
  void _addDose(BuildContext context, DoseSchedule newDose) {
    if (doses.any((dose) => dose.doseTime == newDose.doseTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That time is already added.')),
      );
      return;
    }
    final updated = [...doses, newDose]
      ..sort((a, b) => a.doseTime.compareTo(b.doseTime));
    onChanged(updated);
  }

  /// Opens the clock picker and returns "HH:MM", or null if cancelled.
  Future<String?> _pickTime(
    BuildContext context, {
    DoseSchedule? current,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: current?.hour ?? 8,
        minute: current?.minute ?? 0,
      ),
    );
    if (picked == null) return null;
    return '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _addCustomTime(BuildContext context) async {
    final time = await _pickTime(context);
    if (time == null || !context.mounted) return;
    final hour = int.parse(time.split(':')[0]);
    _addDose(
      context,
      DoseSchedule(
        timeOfDay: DoseSchedule.timeOfDayForHour(hour),
        doseTime: time,
      ),
    );
  }

  Future<void> _changeTime(BuildContext context, int index) async {
    final time = await _pickTime(context, current: doses[index]);
    if (time == null || !context.mounted) return;
    final updated = [...doses];
    updated[index] = DoseSchedule(
      timeOfDay: doses[index].timeOfDay,
      doseTime: time,
    );
    updated.sort((a, b) => a.doseTime.compareTo(b.doseTime));
    onChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = doses.length < maxDoses;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dose times *',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: highlightAsUnclear ? danger : null,
          ),
        ),
        if (highlightAsUnclear)
          const Text(
            "Couldn't read the times clearly. Please check.",
            style: TextStyle(color: danger, fontSize: 12),
          ),
        const SizedBox(height: 8),
        if (doses.isEmpty)
          const Text(
            'No dose time yet. Add at least one.',
            style: TextStyle(color: danger, fontSize: 13),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < doses.length; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DoseTimeTile(
                    dose: doses[i],
                    onTap: () => _changeTime(context, i),
                  ),
                  IconButton(
                    tooltip: 'Remove time',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => onChanged([...doses]..removeAt(i)),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final timeOfDay in ['morning', 'noon', 'night'])
              ActionChip(
                label: Text(
                  '+ ${timeOfDay[0].toUpperCase()}${timeOfDay.substring(1)}',
                ),
                onPressed: canAdd
                    ? () async {
                        final time = await _pickTime(
                          context,
                          current: DoseSchedule.fromTimeOfDay(timeOfDay),
                        );
                        if (time == null || !context.mounted) return;
                        _addDose(
                          context,
                          DoseSchedule(timeOfDay: timeOfDay, doseTime: time),
                        );
                      }
                    : null,
              ),
            ActionChip(
              label: const Text('+ Custom time'),
              onPressed: canAdd ? () => _addCustomTime(context) : null,
            ),
          ],
        ),
      ],
    );
  }
}
