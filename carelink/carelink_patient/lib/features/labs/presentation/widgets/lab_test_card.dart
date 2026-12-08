import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import 'lab_panel.dart';
import '../utils/lab_formatters.dart';
import '../utils/lab_category_icons.dart';

class LabTestCard extends StatelessWidget {
  const LabTestCard({super.key, required this.test, required this.onSelect});

  final LabTest test;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LabPanel(
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0FA37F), Color(0xFF005D55)],
                ),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(labIcon(test.category), color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    test.name,
                    style: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    test.sampleType,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  Text(
                    'From ${labMoney(test.minFee)}',
                    style: const TextStyle(
                      color: green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onSelect,
              style: FilledButton.styleFrom(
                backgroundColor: green,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              child: const Text('Select Test'),
            ),
          ],
        ),
      ),
    );
  }
}
