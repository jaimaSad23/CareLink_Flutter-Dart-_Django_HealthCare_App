import 'package:flutter/material.dart';

import '../../../../core/widgets/carelink_ui.dart';
import '../../../../core/theme/carelink_colors.dart';

class LabHero extends StatelessWidget {
  const LabHero({super.key, required this.onViewResults, required this.onBookTest});

  final VoidCallback onViewResults;
  final VoidCallback onBookTest;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lab Tests',
                      style: TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 28,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Book diagnostic tests with accuracy, safety and convenience.',
                      style: TextStyle(color: muted, height: 1.4, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Image.asset(
                  'assets/images/lab_hero_bg.png',
                  width: 148,
                  height: 100,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Container(
                    width: 148,
                    height: 100,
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
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OutlinedButton.icon(
            onPressed: onBookTest,
            icon: const Icon(Icons.science_outlined),
            label: const Text('Book a Test →'),
          ),
          TextButton.icon(
            onPressed: onViewResults,
            style: TextButton.styleFrom(foregroundColor: green),
            icon: const Icon(Icons.assignment_outlined),
            label: const Text('Test results'),
          ),
          ]),
        ],
      ),
    );
  }
}
