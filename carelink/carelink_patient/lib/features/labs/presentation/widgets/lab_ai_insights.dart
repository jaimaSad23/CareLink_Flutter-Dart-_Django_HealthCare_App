import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import 'lab_panel.dart';

class LabAiInsights extends StatelessWidget {
  const LabAiInsights({super.key, required this.onOpenAssistant});
  final VoidCallback onOpenAssistant;

  @override
  Widget build(BuildContext context) => LabPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'AI Insights & Recommendations',
          style: TextStyle(
            color: navy,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Ask the AI Assistant about general test information. Do not share private medical records in this development app.',
          style: TextStyle(color: muted),
        ),
        TextButton.icon(
          onPressed: onOpenAssistant,
          icon: const Icon(Icons.smart_toy_outlined),
          label: const Text('Open AI Assistant'),
        ),
      ],
    ),
  );
}
