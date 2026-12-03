import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class LabPanel extends StatelessWidget {
  const LabPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: cardBorder),
    ),
    child: child,
  );
}
