import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

/// Extracted from the original directory screen; owns only its UI.
class DoctorSearchBar extends StatelessWidget {
  const DoctorSearchBar({
    super.key,
    required this.controller,
    required this.onSearchChanged,
    required this.onFilterPressed,
  });
  final TextEditingController controller;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onFilterPressed;
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: mintSurface,
        border: Border.all(color: Colors.white, width: 1.5),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: green.withValues(alpha: 0.07),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 17),
          const Icon(Icons.search_rounded, color: navy, size: 29),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onSearchChanged,
              style: const TextStyle(color: navy, fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Search doctors, specialties or hospitals...',
                hintStyle: TextStyle(color: muted, fontSize: 13),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
              ),
            ),
          ),
          Container(width: 1, height: 28, color: const Color(0xFFE5EBED)),
          IconButton(
            tooltip: 'Filter specialties',
            onPressed: onFilterPressed,
            icon: const Icon(Icons.tune_rounded, color: green, size: 26),
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}
