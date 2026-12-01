import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../utils/lab_formatters.dart';

class LabBookingBottomBar extends StatelessWidget {
  const LabBookingBottomBar({
    super.key,
    required this.amount,
    required this.hasOffering,
    required this.canAdd,
    required this.isAdding,
    required this.onAdd,
  });

  final double amount;
  final bool hasOffering;
  final bool canAdd;
  final bool isAdding;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    labMoney(amount),
                    style: const TextStyle(
                      color: green,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    !hasOffering ? 'Starting fee' : 'Total fee',
                    style: const TextStyle(color: muted),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FilledButton.icon(
                onPressed: canAdd ? onAdd : null,
                icon: const Icon(Icons.add_shopping_cart),
                label: Text(isAdding ? 'Adding…' : 'Add to Cart'),
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  minimumSize: const Size(0, 52),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
