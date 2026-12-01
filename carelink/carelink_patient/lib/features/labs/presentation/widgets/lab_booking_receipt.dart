import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import '../utils/lab_formatters.dart';
import 'lab_panel.dart';

class LabBookingReceipt extends StatelessWidget {
  const LabBookingReceipt({super.key, required this.booking});
  final LabBooking booking;

  @override
  Widget build(BuildContext context) => LabPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Booking #${booking.id}', style: const TextStyle(color: green, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(booking.testName, style: const TextStyle(color: navy, fontWeight: FontWeight.bold, fontSize: 19)),
        Text(booking.centerName),
        Text(labWhen(context, booking.startsAt)),
        Text(booking.collectionMethod == 'home' ? 'Home collection: ${booking.address}' : 'Visit diagnostic center'),
        const Divider(),
        Text('Status: ${booking.statusLabel}', style: const TextStyle(color: navy, fontWeight: FontWeight.bold)),
        Text('Total: ${labMoney(booking.fee)}'),
        Text(booking.paymentStatus == 'test_recorded' ? 'Test checkout recorded — no funds collected.' : 'Payment due; no funds collected.'),
      ],
    ),
  );
}
