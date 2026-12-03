import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import 'lab_panel.dart';

class LabError extends StatelessWidget {
  const LabError({super.key, required this.message, required this.retry});
  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => LabPanel(
    child: Column(
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: navy),
        ),
        TextButton(onPressed: retry, child: const Text('Retry')),
      ],
    ),
  );
}
