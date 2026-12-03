// ==================================================
// WIDGET: FrequencyScheduleSelector
// PURPOSE: A 2-way frequency toggle for medication schedule:
//          - Daily (takes doses every day)
//          - Once in a ... (takes doses once every X days, from 1 to 30 days)
//          Features a compact calendar-style 1–30 grid (no horizontal scrolling or truncation).
// USED BY: MedicineFormSheet (page 1) and ExtractedMedicineEditSheet (page 2)
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class FrequencyScheduleSelector extends StatelessWidget {
  final bool isDaily;
  final int intervalDays; // 1 to 30
  final ValueChanged<bool> onDailyChanged;
  final ValueChanged<int> onIntervalDaysChanged;

  const FrequencyScheduleSelector({
    super.key,
    required this.isDaily,
    required this.intervalDays,
    required this.onDailyChanged,
    required this.onIntervalDaysChanged,
  });

  static String intervalLabel(int days) {
    if (days == 1) return 'Every 1 day';
    if (days == 2) return 'Every 2 days (Alternate)';
    if (days == 7) return 'Every 7 days (Weekly)';
    if (days == 14) return 'Every 14 days (Bi-weekly)';
    if (days == 30) return 'Every 30 days (Monthly)';
    return 'Every $days days';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.repeat_rounded, size: 18, color: green),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Schedule Frequency',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: navy,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  isDaily ? 'Daily schedule' : intervalLabel(intervalDays),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: green,
                  ),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // SECTION 1: 2-way toggle (Daily vs Once in a ...)
          Row(
            children: [
              Expanded(
                child: _ToggleButton(
                  selected: isDaily,
                  label: 'Daily',
                  icon: Icons.calendar_today_rounded,
                  onTap: () => onDailyChanged(true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ToggleButton(
                  selected: !isDaily,
                  label: 'Once in a ...',
                  icon: Icons.event_repeat_rounded,
                  onTap: () => onDailyChanged(false),
                ),
              ),
            ],
          ),

          // SECTION 2: Calendar-Style Grid (Days 1 to 30)
          if (!isDaily) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Select Repeat Day Interval:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
                Text(
                  'Day $intervalDays of 30',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 6 columns x 5 rows grid (fits on any screen without truncation)
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 30,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 6,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
                childAspectRatio: 1.35,
              ),
              itemBuilder: (context, index) {
                final dayNumber = index + 1;
                final isSelected = intervalDays == dayNumber;

                return InkWell(
                  onTap: () => onIntervalDaysChanged(dayNumber),
                  borderRadius: BorderRadius.circular(8),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? green : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? green : const Color(0xFFE5E7EB),
                        width: isSelected ? 1.5 : 1,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: green.withValues(alpha: 0.25),
                                blurRadius: 3,
                                offset: const Offset(0, 1.5),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      '$dayNumber',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: isSelected ? Colors.white : navy,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _ToggleButton extends StatelessWidget {
  final bool selected;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _ToggleButton({
    required this.selected,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? green : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? green : const Color(0xFFD1D5DB)),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: green.withValues(alpha: 0.18),
                    blurRadius: 4,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? Colors.white : muted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : navy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
