// category_chip.dart
// ONE category button (icon + name) of the horizontal category list.
// isSelected = true  -> it is highlighted (green border).

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class CategoryChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const CategoryChip({
    super.key,
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 72,
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: isSelected ? const [Color(0xE9E9FFF4), Color(0xD0BCEBD9)] : const [Color(0xF2FFFFFF), Color(0xCCCDEDE1)]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? green : Colors.white,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon only (no circle behind it), like the design
            Icon(icon, size: 26, color: green),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: navy, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
