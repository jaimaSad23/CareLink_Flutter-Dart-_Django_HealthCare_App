// quantity_selector.dart
// The  [ - ]  1  [ + ]  control.
// It does NOT keep the number itself. The details page keeps the number,
// and this widget only shows it and tells the page when - or + is pressed.

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class QuantitySelector extends StatelessWidget {
  final int quantity;
  final void Function(int) onChanged; // called with the NEW quantity

  const QuantitySelector({
    super.key,
    required this.quantity,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: mint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove),
            color: green,
            // can not go below 1  (null = button disabled)
            onPressed: quantity > 1 ? () => onChanged(quantity - 1) : null,
          ),
          // white box with the number
          Container(
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            color: green,
            // can not go above 10
            onPressed: quantity < 10 ? () => onChanged(quantity + 1) : null,
          ),
        ],
      ),
    );
  }
}
