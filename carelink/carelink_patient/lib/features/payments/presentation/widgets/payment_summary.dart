import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/payment_details.dart';

class PaymentSummary extends StatelessWidget {
  const PaymentSummary({super.key, required this.details});
  final PaymentDetails details;

  Widget _line(String label, String value, {bool total = false}) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: total ? navy : muted,
            fontSize: total ? 16 : 14,
            fontWeight: total ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Text(
        value,
        style: TextStyle(
          color: total ? green : navy,
          fontSize: total ? 20 : 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Bill Summary',
          style: TextStyle(
            color: navy,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 14),
        _line(details.amountLabel, '৳ ${details.amount.toStringAsFixed(2)}'),
        const Divider(height: 28),
        _line(
          'Total Payable',
          '৳ ${details.amount.toStringAsFixed(2)}',
          total: true,
        ),
      ],
    ),
  );
}
