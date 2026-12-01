import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../cart/presentation/widgets/cart_icon.dart';

class LabHeader extends StatelessWidget {
  const LabHeader({super.key, required this.onOpenResults});

  final VoidCallback onOpenResults;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Image.asset(
              'assets/images/carelink_logo.png',
              width: 150,
              height: 45,
              fit: BoxFit.contain,
              errorBuilder: (_, error, stack) => const Text(
                'CareLink',
                style: TextStyle(
                  color: green,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
        const CartIcon(),
        IconButton(
          onPressed: onOpenResults,
          tooltip: 'My tests and reports',
          icon: const Icon(
            Icons.assignment_outlined,
            color: navy,
          ),
        ),
      ],
    );
  }
}
