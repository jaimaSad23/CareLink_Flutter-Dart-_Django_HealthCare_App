import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/carelink_ui.dart';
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

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 300 ? 4 : 2;
          return Wrap(
            runSpacing: 14,
            children: [
              for (var i = 0; i < items.length; i++)
                SizedBox(
                  width: constraints.maxWidth / columns,
                  child: Column(
                    children: [
                      IconBadge(icon: items[i].$1, size: 38),
                      const SizedBox(height: 8),
                      Text(
                        items[i].$3,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: navy,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        items[i].$2,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: muted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
