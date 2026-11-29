import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

/// Three display-only shortcuts, with matching widths and heights.
class HomeQuickActions extends StatelessWidget {
  const HomeQuickActions({super.key});

  @override
  Widget build(BuildContext context) => const IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _ActionCard(
            icon: Icons.medication_outlined,
            label: 'Your\nMedication',
          ),
        ),
        SizedBox(width: 8),
        Expanded(
          child: _ActionCard(
            icon: Icons.description_outlined,
            label: 'Upload\nPrescription',
          ),
        ),
        SizedBox(width: 8),
        Expanded(
          child: _ActionCard(
            icon: Icons.science_outlined,
            label: 'View Test\nResults',
          ),
        ),
      ],
    ),
  );
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 116),
    padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: const BoxDecoration(color: mint, shape: BoxShape.circle),
          child: Icon(icon, color: green, size: 23),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: const TextStyle(
            color: navy,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        ),
        const Spacer(),
        const SizedBox(height: 4),
        const Align(
          alignment: Alignment.centerRight,
          child: Icon(Icons.arrow_forward_rounded, color: muted, size: 17),
        ),
      ],
    ),
  );
}
