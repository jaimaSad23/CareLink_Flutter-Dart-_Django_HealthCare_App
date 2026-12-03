import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class MedicineCartPanel extends StatelessWidget {
  const MedicineCartPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: cardBorder),
    ),
    child: child,
  );
}
