// info_chip.dart
// A small rounded tag with an icon and text. Example: [⚡ Pain Relief]
// Used on the details page (category, used for, prescription).

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const InfoChip({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44, // all 3 chips have the same size
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: mint,
        borderRadius: BorderRadius.circular(22),
      ),
      // scaleDown = the content only gets smaller if the chip is too narrow (never bigger)
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            Icon(icon, size: 16, color: green),
            const SizedBox(width: 6),
            Text(text, style: const TextStyle(fontSize: 13, color: navy)),
          ],
        ),
      ),
    );
  }
}
