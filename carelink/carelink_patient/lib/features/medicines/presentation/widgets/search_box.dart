// search_box.dart
// The search text field. Every time the user types a letter, onChanged runs
// (the page then asks the API for the matching medicines).
// The small filter button on the right tells the page (onFilterTap) that the user wants to filter.
// If a filter is active, a small red dot is shown on that button.

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class SearchBox extends StatelessWidget {
  final TextEditingController controller;
  final void Function(String) onChanged;
  final VoidCallback onFilterTap;
  final bool isFilterActive;

  const SearchBox({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onFilterTap,
    required this.isFilterActive,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'Search medicines (e.g. Paracetamol, Augmentin)',
        hintStyle: const TextStyle(fontSize: 14, color: muted),
        prefixIcon: const Icon(Icons.search, color: navy),
        suffixIcon: IconButton(
          // Badge shows the red dot only when a filter is active
          icon: Badge(
            smallSize: 8,
            isLabelVisible: isFilterActive,
            child: const Icon(Icons.tune, color: navy),
          ),
          onPressed: onFilterTap,
        ),
        filled: true,
        fillColor: glassMint,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: const BorderSide(color: Colors.white, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: const BorderSide(color: Colors.white, width: 1.5),
        ),
      ),
    );
  }
}
