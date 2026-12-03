// ==================================================
// WIDGET: PatientVitalsRow
// PURPOSE: The "Patient Vitals (from prescription)" tiles on page 2:
//          Blood Pressure · Heart Rate · Height · Weight.
//          Values the AI didn't find show as "—" (never guessed).
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/prescription_analysis.dart';

class PatientVitalsRow extends StatelessWidget {
  final PatientVitals vitals;

  const PatientVitalsRow({super.key, required this.vitals});

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (Icons.favorite_rounded, 'Blood Pressure', vitals.bloodPressure),
      (Icons.favorite_border_rounded, 'Heart Rate', vitals.heartRate),
      (Icons.accessibility_new_rounded, 'Height', vitals.height),
      (Icons.scale_rounded, 'Weight', vitals.weight),
    ];

    return Row(
      children: [
        for (int i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: mint,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(tiles[i].$1, color: green, size: 14),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tiles[i].$2,
                      style: const TextStyle(
                        fontSize: 10,
                        color: muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tiles[i].$3 ?? '—',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        color: navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
