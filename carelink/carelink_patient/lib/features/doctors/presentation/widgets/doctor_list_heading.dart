import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class DoctorListHeading extends StatelessWidget {
  const DoctorListHeading({
    super.key,
    required this.sortBy,
    required this.onSortChanged,
  });

  final String sortBy;
  final ValueChanged<String?> onSortChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Available Doctors',
            style: TextStyle(
              color: navy,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const Text('Sort By', style: TextStyle(color: muted, fontSize: 12)),
        const SizedBox(width: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: sortBy,
              isDense: true,
              icon: const Icon(Icons.keyboard_arrow_down, color: green),
              style: const TextStyle(color: muted, fontSize: 12),
              items:
                  [
                    'Default',
                    'Name',
                    'Fee: Low to High',
                    'Fee: High to Low',
                    'Experience',
                    'Rating: High to Low',
                    'Rating: Low to High',
                  ].map((value) {
                    return DropdownMenuItem(value: value, child: Text(value));
                  }).toList(),
              onChanged: onSortChanged,
            ),
          ),
        ),
      ],
    );
  }
}
