import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class LabHero extends StatelessWidget {
  const LabHero({super.key});


  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lab Tests',
                style: TextStyle(
                  color: navy,
                  fontWeight: FontWeight.bold,
                  fontSize: 30,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'Book diagnostic tests and choose your preferred diagnostic center.',
                style: TextStyle(color: muted, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(22),
          ),
          child: const Icon(
            Icons.biotech_outlined,
            color: green,
            size: 54,
          ),
        ),
      ],
    );
  }
}
