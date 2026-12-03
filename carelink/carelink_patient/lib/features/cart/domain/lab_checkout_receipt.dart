import '../../labs/domain/lab_models.dart';

class LabCheckoutReceipt {
  const LabCheckoutReceipt({
    required this.bookings,
    required this.paymentId,
    required this.amount,
    required this.paymentStatus,
  });
  final List<LabBooking> bookings;
  final String paymentId, paymentStatus;
  final double amount;
  factory LabCheckoutReceipt.fromJson(Map<String, dynamic> j) =>
      LabCheckoutReceipt(
        bookings: (j['bookings'] as List)
            .map((v) => LabBooking.fromJson(v as Map<String, dynamic>))
            .toList(),
        paymentId: j['payment_id'] as String,
        amount: double.parse(j['payment_amount'].toString()),
        paymentStatus: j['payment_status'] as String,
      );
}
