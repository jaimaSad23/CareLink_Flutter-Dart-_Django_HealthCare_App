import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../medicines/presentation/utils/helpers.dart';
import '../../domain/medicine_cart_totals.dart';
import 'medicine_cart_panel.dart';

class MedicineCartSummary extends StatelessWidget {
  const MedicineCartSummary({super.key, required this.totals});
  final MedicineCartTotals totals;

  Widget line(String label, double amount, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: bold ? navy : muted,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        Text(
          formatPrice(amount),
          style: TextStyle(
            color: bold ? green : navy,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => MedicineCartPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Order Summary',
          style: TextStyle(
            color: navy,
            fontWeight: FontWeight.bold,
            fontSize: 19,
          ),
        ),
        const SizedBox(height: 8),
        line('Subtotal', totals.subtotal),
        line('Delivery fee', totals.delivery),
        if (totals.discount > 0) line('Promo discount', -totals.discount),
        const Divider(),
        line('Total Payable', totals.total, bold: true),
        Text(
          totals.deliveryCents == 0
              ? 'Free delivery'
              : 'Free delivery on orders of ৳ 500 or more',
          style: const TextStyle(color: muted, fontSize: 12),
        ),
      ],
    ),
  );
}
