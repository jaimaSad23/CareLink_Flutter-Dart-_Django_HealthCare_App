import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../medicines/presentation/utils/helpers.dart';
import '../../domain/medicine_order_receipt.dart';
import '../widgets/medicine_cart_panel.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

class MedicineOrderSuccessPage extends StatelessWidget {
  const MedicineOrderSuccessPage({super.key, required this.receipt});
  final MedicineOrderReceipt receipt;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      title: const Text('Medicine Checkout'),
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Icon(Icons.check_circle_outline, size: 72, color: green),
              const SizedBox(height: 12),
              const Text(
                'Order Request Submitted',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: navy,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              MedicineCartPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order #${receipt.id}',
                      style: const TextStyle(
                        color: green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final item in receipt.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${item.name} × ${item.quantity} · ${formatPrice(item.lineCents / 100)}',
                        ),
                      ),
                    const Divider(),
                    Text(
                      'Total: ${formatPrice(receipt.total)}',
                      style: const TextStyle(
                        color: green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text('Delivery address: ${receipt.address}'),
                    const SizedBox(height: 8),
                    Text(
                      receipt.paymentStatus == 'test_recorded'
                          ? 'Payment method recorded. Payment due.'
                          : 'Payment due. No funds collected.',
                    ),
                    const Text(
                      'Your order request is recorded. Delivery is not yet confirmed.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context)
                        .pushNamedAndRemoveUntil('/medicines', (_) => false),
                child: const Text('Back to Medicines'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
