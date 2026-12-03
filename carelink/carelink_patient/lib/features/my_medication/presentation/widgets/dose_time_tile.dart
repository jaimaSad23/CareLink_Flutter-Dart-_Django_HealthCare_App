// ==================================================
// WIDGET: DoseTimeTile
// PURPOSE: The "☀ Morning 08:00 AM" tile inside a medicine card (design screenshot 1).
//          Compact layout so Morning, Noon, and Night fit side-by-side in one row.
//          Tapping it calls onTap (page 1 opens the Edit Schedule sheet).
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/dose_schedule.dart';

class DoseTimeTile extends StatelessWidget {
  final DoseSchedule dose;
  final VoidCallback? onTap;

  const DoseTimeTile({super.key, required this.dose, this.onTap});

  /// Icon + colour for each time of day (sun, cloud, moon).
  static (IconData, Color) iconFor(String timeOfDay) {
    switch (timeOfDay) {
      case 'morning':
        return (Icons.wb_sunny_rounded, const Color(0xFFF59E0B));
      case 'noon':
        return (Icons.wb_cloudy_rounded, const Color(0xFF60A5FA));
      case 'evening':
        return (Icons.wb_twilight_rounded, const Color(0xFFF97316));
      case 'night':
        return (Icons.nightlight_round, const Color(0xFF8B5CF6));
      default:
        return (Icons.schedule, muted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (icon, color) = iconFor(dose.timeOfDay);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 5),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dose.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: navy,
                  ),
                ),
                Text(
                  dose.displayTime,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
