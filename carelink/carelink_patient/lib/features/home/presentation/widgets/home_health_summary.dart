import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/patient_account.dart';

/// Saved health measurements for the current patient.
class HomeHealthSummary extends StatelessWidget {
  const HomeHealthSummary({super.key, required this.account});

  final PatientAccount account;

  @override
  Widget build(BuildContext context) {
    String measure(double? value, String unit) => value == null
        ? '—'
        : '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)} $unit';
    final items = [
      (Icons.height_rounded, 'Height', measure(account.heightCm, 'cm')),
      (
        Icons.monitor_weight_outlined,
        'Weight',
        measure(account.weightKg, 'kg'),
      ),
      (
        Icons.monitor_heart_outlined,
        'BMI',
        account.bmi?.toStringAsFixed(1) ?? '—',
      ),
      (
        Icons.cake_outlined,
        'Age',
        account.age == null ? '—' : '${account.age} yrs',
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 270 ? 4 : 2;
          return Wrap(
            runSpacing: 12,
            children: [
              for (var i = 0; i < items.length; i++)
                SizedBox(
                  width: constraints.maxWidth / columns,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      border: i % columns == columns - 1
                          ? null
                          : const Border(right: BorderSide(color: cardBorder)),
                    ),
                    child: Column(
                      children: [
                        Icon(items[i].$1, color: green, size: 23),
                        const SizedBox(height: 4),
                        Text(
                          items[i].$2,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: muted, fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[i].$3,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: navy,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
