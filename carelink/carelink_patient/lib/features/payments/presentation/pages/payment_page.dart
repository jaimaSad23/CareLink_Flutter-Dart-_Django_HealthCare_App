import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/payment_details.dart';
import '../widgets/payment_method_card.dart';
import '../widgets/payment_summary.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

/// Source features supply the checkout details and server confirmation callback.
class PaymentPage<T> extends StatefulWidget {
  const PaymentPage({
    super.key,
    required this.details,
    required this.onConfirm,
    this.confirmLabel = 'Confirm Booking',
    this.initialMethod = 'pay_later',
    this.initialWallet = 'bkash',
    this.recordDoctorCheckout = false,
  });
  final String confirmLabel, initialMethod, initialWallet;
  final bool recordDoctorCheckout;
  final PaymentDetails details;
  final Future<T> Function(PaymentSelection) onConfirm;

  @override
  State<PaymentPage<T>> createState() => _PaymentPageState<T>();
}

class _PaymentPageState<T> extends State<PaymentPage<T>> {
  final String checkoutId = PaymentSelection.newCheckoutId();
  late String method = widget.initialMethod;
  late String wallet = widget.initialWallet;
  bool busy = false;
  String? error;

  Future<void> confirm() async {
    if (busy || method.isEmpty) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final receipt = await widget.onConfirm(
        PaymentSelection(
          checkoutId: checkoutId,
          method: method,
          walletProvider: method == 'wallet' ? wallet : '',
          expectedAmount: widget.details.amount.toStringAsFixed(2),
        ),
      );
      if (!mounted) return;
      // Allow the successful result to pop even while the request was locked.
      setState(() => busy = false);
      Navigator.of(context).pop(receipt);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = e.toString();
        });
    }
  }

  String walletLabel() => method == 'card' ? 'Card' :
      const {'bkash': 'bKash', 'nagad': 'Nagad', 'rocket': 'Rocket'}[wallet] ?? 'E-Wallet';

  VoidCallback? select(String value) => busy
      ? null
      : () => setState(() {
          method = value;
          error = null;
        });

  Widget walletChip(String id, String label, Color color) => ChoiceChip(
    label: Text(label),
    avatar: CircleAvatar(
      backgroundColor: color,
      radius: 10,
      child: Text(
        label[0],
        style: const TextStyle(color: Colors.white, fontSize: 11),
      ),
    ),
    selected: wallet == id,
    selectedColor: mint,
    labelStyle: const TextStyle(color: navy, fontWeight: FontWeight.w600),
    onSelected: busy ? null : (_) => setState(() => wallet = id),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: CareLinkAppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: navy,
        title: const Text(
          'Payment',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: mintSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CircleAvatar(
                        backgroundColor: mint,
                        foregroundColor: green,
                        child: Icon(Icons.receipt_long_outlined),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.details.title,
                              style: const TextStyle(
                                color: navy,
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.details.subtitle,
                              style: const TextStyle(
                                color: muted,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Payment Method',
                  style: TextStyle(
                    color: navy,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                PaymentMethodCard(
                  selected: method == 'pay_later',
                  title: widget.details.payLaterTitle,
                  subtitle: widget.details.payLaterSubtitle,
                  icon: Icons.payments_outlined,
                  onTap: select('pay_later'),
                ),
                const SizedBox(height: 10),
                PaymentMethodCard(
                  selected: method == 'wallet',
                  title: 'E-Wallet',
                  subtitle: 'bKash / Nagad / Rocket',
                  icon: Icons.account_balance_wallet_outlined,
                  onTap: select('wallet'),
                  child: method == 'wallet'
                      ? Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            walletChip(
                              'bkash',
                              'bKash',
                              const Color(0xFFD12053),
                            ),
                            walletChip(
                              'nagad',
                              'Nagad',
                              const Color(0xFFEA6A24),
                            ),
                            walletChip(
                              'rocket',
                              'Rocket',
                              const Color(0xFF8B287B),
                            ),
                          ],
                        )
                      : null,
                ),
                const SizedBox(height: 10),
                PaymentMethodCard(
                  selected: method == 'card',
                  title: 'Card',
                  subtitle: 'Visa / Mastercard',
                  icon: Icons.credit_card_outlined,
                  onTap: select('card'),
                ),
                const SizedBox(height: 12),
                if (method.isNotEmpty && method != 'pay_later')
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: mint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline, color: green, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.recordDoctorCheckout
                                ? 'Your checkout will be recorded and your appointment request submitted. No money will be transferred.'
                                : 'Your preferred payment method will be recorded. Online payment is not collected in this app.',
                            style: const TextStyle(
                              color: navy,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                PaymentSummary(details: widget.details),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red, height: 1.4),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                method.isEmpty
                    ? 'Select a payment method.'
                    : method == 'pay_later'
                        ? 'Pay at consultation.'
                        : widget.recordDoctorCheckout
                            ? 'Checkout · ${walletLabel()}'
                            : 'Payment due · method recorded',
                style: const TextStyle(color: muted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: busy || method.isEmpty ? null : confirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 54),
                    shape: const StadiumBorder(),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                '${widget.confirmLabel} · ৳ ${widget.details.amount.toStringAsFixed(2)}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded, size: 20),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
