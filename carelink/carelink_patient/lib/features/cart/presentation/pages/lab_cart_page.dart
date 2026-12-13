import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../labs/presentation/widgets/lab_ui.dart';
import '../../../payments/domain/payment_details.dart';
import '../../../payments/presentation/pages/payment_page.dart';
import '../../data/lab_cart_service.dart';
import '../../domain/lab_cart_item.dart';
import '../../domain/lab_checkout_receipt.dart';
import 'lab_checkout_success_page.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/widgets/carelink_skeleton.dart';

class LabCartPage extends StatefulWidget {
  const LabCartPage({super.key});
  @override
  State<LabCartPage> createState() => _LabCartPageState();
}

class _LabCartPageState extends State<LabCartPage> {
  List<LabCartItem> items = [];
  bool loading = true, busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rows = await LabCartService.fetch();
      if (mounted) setState(() => items = rows);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> remove(int id) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final rows = await LabCartService.remove(id);
      if (mounted) setState(() => items = rows);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  double get testSubtotal =>
      items.fold<double>(0, (sum, item) => sum + item.fee);
  double get collectionSubtotal =>
      items.fold<double>(0, (sum, item) => sum + item.collectionFee);
  double get total => items.fold<double>(0, (sum, item) => sum + item.total);
  bool get canCheckout =>
      !loading &&
      !busy &&
      error == null &&
      items.isNotEmpty &&
      items.every((i) => i.available);
  Future<void> checkout() async {
    if (!canCheckout) return;
    final selected = List<LabCartItem>.of(items);
    final fee = total;
    setState(() => busy = true);
    final receipt = await Navigator.of(context).push<LabCheckoutReceipt>(
      MaterialPageRoute(
        builder: (_) => PaymentPage<LabCheckoutReceipt>(
          details: PaymentDetails(
            title: 'Lab checkout (${selected.length} tests)',
            subtitle: selected
                .map(
                  (i) =>
                      '${i.testName} — ${labMoney(i.total)}\n${i.centerName} · ${labConfirmedWhen(context, i.startsAt)}',
                )
                .join('\n\n'),
            amount: fee,
            amountLabel: 'Combined Lab Fees',
            payLaterTitle: 'Pay at Collection',
            payLaterSubtitle: 'Pay the relevant center or collection service; no funds collected now',
          ),
          onConfirm: (p) =>
              LabCartService.checkout(selected.map((i) => i.id).toList(), p),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => busy = false);
    if (receipt != null) {
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => LabCheckoutSuccessPage(receipt: receipt),
        ),
      );
    } else {
      await load();
    }
  }

  Widget line(String label, double value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: muted)),
        ),
        Text(
          labMoney(value),
          style: const TextStyle(color: navy, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
      scrolledUnderElevation: 0,
      title: const Text(
        'Lab Cart',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      actions: [
        IconButton(
          onPressed: loading || busy ? null : load,
          tooltip: 'Refresh cart',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: loading
              ? const CareLinkSkeleton()
              : error != null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: LabError(message: error!, retry: load),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Selected Tests (${items.length})',
                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.bold,
                        fontSize: 24,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (items.isEmpty)
                      LabPanel(
                        child: Column(
                          children: [
                            const Icon(
                              Icons.biotech_outlined,
                              color: green,
                              size: 60,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Your lab cart is empty.',
                              style: TextStyle(
                                color: navy,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Choose a test from the Labs page, select a center and slot, then add it to your cart.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: muted),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: () => Navigator.of(context)
                                  .pushNamedAndRemoveUntil(
                                    '/labs',
                                    (route) => false,
                                  ),
                              child: const Text('Browse Lab Tests'),
                            ),
                          ],
                        ),
                      ),
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LabPanel(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const CircleAvatar(
                                backgroundColor: mint,
                                foregroundColor: green,
                                child: Icon(Icons.science_outlined),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.testName,
                                      style: const TextStyle(
                                        color: navy,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    Text(
                                      item.centerName,
                                      style: const TextStyle(color: muted),
                                    ),
                                    Text(
                                      labConfirmedWhen(context, item.startsAt),
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      item.collectionMethod == 'home'
                                          ? 'Home collection: ${item.address}'
                                          : 'Visit diagnostic center',
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      labMoney(item.total),
                                      style: const TextStyle(
                                        color: green,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 17,
                                      ),
                                    ),
                                    if (!item.available)
                                      Text(
                                        item.issue,
                                        style: const TextStyle(
                                          color: Colors.red,
                                          fontSize: 12,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: busy ? null : () => remove(item.id),
                                tooltip: 'Remove ${item.testName}',
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (items.isNotEmpty) ...[
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => Navigator.of(context)
                                  .pushNamedAndRemoveUntil(
                                    '/labs',
                                    (route) => false,
                                  ),
                        icon: const Icon(Icons.add),
                        label: const Text('Add More Tests'),
                      ),
                      const SizedBox(height: 12),
                      LabPanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Bill Summary',
                              style: TextStyle(
                                color: navy,
                                fontWeight: FontWeight.bold,
                                fontSize: 19,
                              ),
                            ),
                            const SizedBox(height: 8),
                            line('Test fees', testSubtotal),
                            line('Home collection fees', collectionSubtotal),
                            const Divider(),
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Total Payable',
                                    style: TextStyle(
                                      color: navy,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                                Text(
                                  labMoney(total),
                                  style: const TextStyle(
                                    color: green,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 20,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'All selected tests will be booked together. Slots are checked again at checkout.',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      if (items.any((i) => !i.available))
                        const Text(
                          'Remove unavailable tests before proceeding.',
                          style: TextStyle(color: Colors.red),
                        ),
                    ],
                  ],
                ),
        ),
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: canCheckout ? checkout : null,
          icon: const Icon(Icons.arrow_forward),
          label: Text('Proceed to Checkout · ${labMoney(total)}'),
          style: FilledButton.styleFrom(
            backgroundColor: green,
            minimumSize: const Size(0, 52),
          ),
        ),
      ),
    ),
  );
}
