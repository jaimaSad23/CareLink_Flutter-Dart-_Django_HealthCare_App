import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../labs/presentation/pages/lab_results_page.dart';
import '../../../labs/presentation/widgets/lab_ui.dart';
import '../../domain/lab_checkout_receipt.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

class LabCheckoutSuccessPage extends StatelessWidget {
  const LabCheckoutSuccessPage({super.key, required this.receipt});
  final LabCheckoutReceipt receipt;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
      title: const Text('Lab Booking'),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Icon(Icons.check_circle_outline, color: green, size: 72),
              const SizedBox(height: 12),
              const Text(
                'Booking Requests Submitted',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: navy,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${receipt.bookings.length} tests · One checkout',
                textAlign: TextAlign.center,
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 16),
              for (final b in receipt.bookings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: LabPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Booking #${b.id}',
                          style: const TextStyle(
                            color: green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          b.testName,
                          style: const TextStyle(
                            color: navy,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        Text(b.centerName),
                        Text(labConfirmedWhen(context, b.startsAt)),
                        Text(
                          b.collectionMethod == 'home'
                              ? 'Home collection: ${b.address}'
                              : 'Visit diagnostic center',
                        ),
                        Text('${b.statusLabel} · ${labMoney(b.fee)}'),
                      ],
                    ),
                  ),
                ),
              LabPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Combined total: ${labMoney(receipt.amount)}',
                      style: const TextStyle(
                        color: green,
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                      ),
                    ),
                    Text(
                      receipt.paymentStatus == 'test_recorded'
                          ? 'Payment method recorded — payment due.'
                          : 'Payment due; no funds collected.',
                    ),
                    const SizedBox(height: 6),
                    const Text('Each test awaits separate lab approval.'),
                    if (receipt.bookings.any((b) => b.isSample))
                      const Text('Center confirmation is required.'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const LabResultsPage()),
                ),
                style: FilledButton.styleFrom(backgroundColor: green),
                child: const Text('My Lab Bookings & Test Results'),
              ),
              OutlinedButton(
                onPressed: () =>
                    Navigator.of(context)
                        .pushNamedAndRemoveUntil('/labs', (route) => false),
                child: const Text('Back to Labs'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
