import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import 'lab_panel.dart';

class LabReportCard extends StatelessWidget {
  const LabReportCard({
    super.key,
    required this.report,
    required this.onDownload,
  });
  final LabReport report;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) => LabPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Report from diagnostic center',
          style: TextStyle(color: navy, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(report.filename),
        const SizedBox(height: 8),
        Text(
          report.summary.isEmpty
              ? 'No separate summary supplied. Refer to the PDF.'
              : report.summary,
          style: const TextStyle(color: navy, height: 1.4),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: onDownload,
          icon: const Icon(Icons.download),
          label: const Text('Download PDF'),
          style: FilledButton.styleFrom(backgroundColor: green),
        ),
      ],
    ),
  );
}
