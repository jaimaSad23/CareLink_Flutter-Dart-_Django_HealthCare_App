import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class LabHeading extends StatelessWidget {
  const LabHeading(this.title, this.icon, {super.key, this.action});
  final String title;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 9),
    child: Row(
      children: [
        Icon(icon, color: green, size: 23),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: navy,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        if (action != null) action!,
      ],
    ),
  );
}
