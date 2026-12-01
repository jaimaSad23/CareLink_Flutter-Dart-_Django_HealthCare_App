import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class LabSearchBar extends StatelessWidget {
  const LabSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'Search tests or diagnostic centers',
        prefixIcon: const Icon(Icons.search, color: navy),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: cardBorder),
        ),
      ),
    );
  }
}
