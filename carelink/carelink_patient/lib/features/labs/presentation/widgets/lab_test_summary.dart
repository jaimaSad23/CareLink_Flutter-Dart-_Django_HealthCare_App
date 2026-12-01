import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import 'lab_panel.dart';
import '../utils/lab_formatters.dart';
import '../utils/lab_category_icons.dart';

class LabTestSummary extends StatelessWidget {
  const LabTestSummary({
    super.key,
    required this.test,
    required this.amount,
    required this.isSample,
  });

  final LabTest test;
  final double amount;
  final bool isSample;

  @override
  Widget build(BuildContext context) {
    return LabPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  color: mint,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  labIcon(test.category),
                  color: green,
                  size: 42,
                ),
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
                        fontSize: 21,
                      ),
                    ),
                    Text(
                      test.sampleType,
                      style: const TextStyle(color: muted),
                    ),
                    Text(
                      labMoney(amount),
                      style: const TextStyle(
                        color: green,
                        fontWeight: FontWeight.bold,
                        fontSize: 24,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (test.reportHours != null)
                Chip(
                  avatar: const Icon(
                    Icons.schedule,
                    size: 17,
                    color: green,
                  ),
                  label: Text(
                    'Estimated report: ${test.reportHours}h',
                  ),
                )
              else
                const Chip(
                  label: Text('Report timing: ask center'),
                ),
              if (isSample)
                const Chip(label: Text('Center confirmation required')),
            ],
          ),
          if (test.description.isNotEmpty)
            Text(
              test.description,
              style: const TextStyle(color: muted, height: 1.4),
            ),
        ],
      ),
    );
  }
}
