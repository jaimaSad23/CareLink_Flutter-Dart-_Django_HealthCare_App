import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import 'lab_panel.dart';

class LabPreparationCard extends StatelessWidget {
  const LabPreparationCard({super.key, required this.test});

  final LabTest test;

  @override
  Widget build(BuildContext context) {
    return LabPanel(
      child: Text(
        test.preparation.isEmpty
            ? 'Confirm preparation with your diagnostic center.'
            : test.preparation,
        style: const TextStyle(color: navy, height: 1.4),
      ),
    );
  }
}
