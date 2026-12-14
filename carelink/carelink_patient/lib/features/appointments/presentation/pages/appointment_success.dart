import 'package:flutter/material.dart';

import '../../domain/appointment_receipt.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

/// Displays information already saved by Django. No extra POST is sent here.
class AppointmentSuccessPage extends StatelessWidget {
  const AppointmentSuccessPage({super.key, required this.receipt});
  final AppointmentReceipt receipt;
  static const green = Color(0xFF07845E);
  static const navy = Color(0xFF10233B);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(backgroundColor: Colors.transparent, title: const Text('Appointment Request')),
    body: SafeArea(child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        AppointmentSuccessCard(receipt: receipt),
        const SizedBox(height: 24),
        SizedBox(width: double.infinity, child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: green, minimumSize: const Size.fromHeight(52)),
          onPressed: () => Navigator.pop(context), child: const Text('Back to Doctor Profile'))),
      ]),
    )),
  );
}

/// Shared by the main doctor page and the assistant, including all receipt details.
class AppointmentSuccessCard extends StatelessWidget {
  const AppointmentSuccessCard({super.key, required this.receipt});
  final AppointmentReceipt receipt;
  static const green = Color(0xFF07845E);
  static const navy = Color(0xFF10233B);
  String get displayTime {
    final parts = receipt.time.split(':');
    final h = int.tryParse(parts.first) ?? 0;
    final m = parts.length > 1 ? parts[1] : '00';
    return '${h % 12 == 0 ? 12 : h % 12}:$m ${h >= 12 ? 'PM' : 'AM'}';
  }

  String get paymentMethodLabel {
    if (receipt.paymentMethod == 'wallet') {
      const providers = {
        'bkash': 'bKash',
        'nagad': 'Nagad',
        'rocket': 'Rocket',
      };
      return providers[receipt.walletProvider] ?? 'E-Wallet';
    }
    if (receipt.paymentMethod == 'card') return 'Card';
    return 'Pay at consultation';
  }

  Widget line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: Colors.black54)),
        ),
        Expanded(
          flex: 2,
          child: Text(
            value.isEmpty ? '—' : value,
            style: const TextStyle(color: navy, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
          children: [
            const Icon(Icons.check_circle_rounded, color: green, size: 72),
            const SizedBox(height: 12),
            const Text(
              'Request Submitted!',
              style: TextStyle(
                fontSize: 24,
                color: navy,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your appointment is pending doctor approval.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Patient Appointment Card',
                    style: TextStyle(
                      fontSize: 18,
                      color: navy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Divider(height: 25),
                  line('Appointment ID', '#${receipt.appointmentId}'),
                  line('Patient', receipt.patientName),
                  line('Patient ID', '#${receipt.patientId}'),
                  line('Doctor', receipt.doctorName),
                  line('Specialty', receipt.specialty),
                  line('Hospital', receipt.hospital),
                  line('Day', receipt.dayOfWeek),
                  line('Time', displayTime),
                  line(
                    'Mode',
                    receipt.mode == 'video' ? 'Video Call' : 'Physical Visit',
                  ),
                  line('Fee', '৳ ${receipt.fee}'),
                  if (receipt.paymentId.isNotEmpty) ...[
                    const Divider(height: 24),
                    line('Payment Method', paymentMethodLabel),
                    line(
                      'Payment Status',
                      receipt.paymentStatus == 'checkout_recorded'
                          ? 'Checkout completed'
                          : receipt.paymentStatus == 'simulated_success'
                              ? 'Historical test checkout — no real charge'
                              : receipt.paymentStatus == 'test_recorded'
                                  ? 'Payment method recorded — payment due'
                                  : receipt.paymentStatus == 'unpaid'
                                      ? 'Pay at consultation'
                                      : 'Payment status unverified',
                    ),
                    if (receipt.paymentStatus == 'checkout_recorded') ...[
                      line('Checkout Amount', '৳ ${receipt.fee}'),
                      line('Funds transferred', 'None'),
                    ] else if (receipt.paymentStatus == 'simulated_success')
                      line('Historical test amount', '৳ ${receipt.paymentTestAmount}')
                    else
                      line('Amount Collected', '৳ ${receipt.paymentAmountCollected}'),
                    line('Payment Reference', receipt.paymentId),
                  ],
                  line('Status', receipt.status.toUpperCase()),
                  if (receipt.patientNote.isNotEmpty)
                    line('Note', receipt.patientNote),
                ],
              ),
            ),
          ],
        );
}
