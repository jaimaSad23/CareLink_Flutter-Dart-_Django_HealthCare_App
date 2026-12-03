import 'dart:math';

/// The same checkout screen can be used by doctor, medicine and lab features.
class PaymentDetails {
  const PaymentDetails({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.amountLabel,
    required this.payLaterTitle,
    required this.payLaterSubtitle,
  });

  final String title, subtitle, amountLabel, payLaterTitle, payLaterSubtitle;
  final double amount;
}

class PaymentSelection {
  const PaymentSelection({
    required this.checkoutId,
    required this.method,
    required this.walletProvider,
    required this.expectedAmount,
  });

  final String checkoutId, method, walletProvider, expectedAmount;

  Map<String, dynamic> toJson() => {
    'checkout_id': checkoutId,
    'payment_method': method,
    'wallet_provider': walletProvider,
    'expected_amount': expectedAmount,
  };

  static String newCheckoutId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
