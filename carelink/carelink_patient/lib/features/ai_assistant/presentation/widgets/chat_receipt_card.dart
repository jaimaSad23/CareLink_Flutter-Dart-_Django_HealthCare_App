import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../appointments/domain/appointment_receipt.dart';
import '../../../appointments/presentation/pages/appointment_success.dart';
import '../../../cart/presentation/pages/lab_cart_page.dart';
import '../../../cart/presentation/pages/medicine_cart_page.dart';
import '../../../home/presentation/pages/profile_support_pages.dart';

/// Result of an action in the chat: a short line to show/read aloud and an
/// optional structured receipt rendered as a [ChatReceiptCard].
typedef ChatResultCallback = void Function(
  String text, [
  Map<String, dynamic>? receipt,
]);

/// Builds the data for a [ChatReceiptCard]. Stored in a chat message's
/// actions under `receipt`, so it survives tab switches with the chat.
abstract final class ChatReceipt {
  static Map<String, dynamic> appointment(AppointmentReceipt r, {String? note}) {
    final video = r.mode.toLowerCase().contains('video');
    String clock(String t) {
      final parts = t.split(':');
      final h = int.tryParse(parts.first) ?? 0;
      final m = parts.length > 1 ? parts[1].padLeft(2, '0') : '00';
      return '${h % 12 == 0 ? 12 : h % 12}:$m ${h >= 12 ? 'PM' : 'AM'}';
    }

    return {
      'type': 'appointment',
      'appointment_data': {
        'appointment_id': r.appointmentId, 'patient_id': r.patientId,
        'doctor_id': r.doctorId, 'slot_id': r.slotId, 'patient_name': r.patientName,
        'doctor_name': r.doctorName, 'specialty': r.specialty, 'hospital': r.hospital,
        'day_of_week': r.dayOfWeek, 'appointment_date': r.appointmentDate,
        'appointment_timestamp': r.appointmentTimestamp, 'time': r.time, 'mode': r.mode,
        'consultation_fee': r.fee, 'patient_note': r.patientNote, 'status': r.status,
        'created_at': r.createdAt, 'payment_id': r.paymentId, 'payment_method': r.paymentMethod,
        'payment_status': r.paymentStatus, 'wallet_provider': r.walletProvider,
      },
      'title': 'Appointment booked',
      'reference': 'APT-${r.appointmentId}',
      'status': r.status.isEmpty ? 'pending' : r.status,
      'headline': r.doctorName,
      'subline': [r.specialty, r.hospital].where((e) => e.isNotEmpty).join(' · '),
      'rows': [
        {'icon': 'event', 'label': 'Schedule', 'value': 'Every ${r.dayOfWeek} · ${clock(r.time)}'},
        {'icon': video ? 'video' : 'clinic', 'label': 'Consultation', 'value': video ? 'Video consultation' : 'In-clinic visit'},
        {'icon': 'payment', 'label': 'Payment', 'value': _payment(r.paymentMethod, r.paymentStatus)},
      ],
      'total_label': 'Consultation fee',
      'total': '৳${_money(r.fee)}',
      'note': note ?? 'The clinic will confirm shortly. You will get a notification.',
      'action': 'appointments',
    };
  }

  static Map<String, dynamic> labCart({
    required String test,
    required String center,
    required String schedule,
    required bool home,
    required String fee,
  }) => {
    'type': 'lab',
    'title': 'Added to lab cart',
    'status': 'in_cart',
    'headline': test,
    'subline': center,
    'rows': [
      {'icon': 'event', 'label': 'Schedule', 'value': schedule},
      {'icon': home ? 'home' : 'clinic', 'label': 'Collection', 'value': home ? 'Home sample collection' : 'Visit diagnostic center'},
    ],
    'total_label': 'Fee',
    'total': '৳${_money(fee)}',
    'note': 'Open the lab cart to complete the booking.',
    'action': 'lab_cart',
  };

  static Map<String, dynamic> medicineCart({
    required List<String> added,
    List<String> unavailable = const [],
    List<String> unmatched = const [],
    List<String> failed = const [],
  }) => {
    'type': 'medicine',
    'title': added.isEmpty ? 'Nothing added to cart' : 'Added to medicine cart',
    'status': added.isEmpty ? 'attention' : 'in_cart',
    'items': added,
    'warnings': [
      if (unavailable.isNotEmpty) 'Out of stock: ${unavailable.join(', ')}',
      if (unmatched.isNotEmpty) 'No exact catalogue match: ${unmatched.join(', ')}',
      if (failed.isNotEmpty) 'Not confirmed, check the cart: ${failed.join(', ')}',
    ],
    'note': 'Prescription-only medicines are checked by a pharmacist before delivery.',
    'action': 'medicine_cart',
  };

  static String _money(String value) {
    final n = double.tryParse(value.replaceAll(RegExp(r'[^\d.]'), ''));
    if (n == null) return value;
    return n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2);
  }

  static String _payment(String method, String status) {
    final m = switch (method) {
      'pay_later' => 'Pay later at the clinic',
      'wallet' => 'Mobile wallet',
      'card' => 'Card',
      _ => method.isEmpty ? 'Pay later' : method,
    };
    return status.isEmpty ? m : '$m · ${status.replaceAll('_', ' ')}';
  }
}

/// A clean confirmation card for bookings and orders made from the chat.
class ChatReceiptCard extends StatelessWidget {
  const ChatReceiptCard({super.key, required this.data});

  final Map<String, dynamic> data;

  static const _icons = {
    'event': Icons.event_available_rounded,
    'video': Icons.videocam_rounded,
    'clinic': Icons.local_hospital_rounded,
    'home': Icons.home_rounded,
    'payment': Icons.payments_rounded,
  };

  ({String label, Color fg, Color bg}) get _status {
    switch ('${data['status']}') {
      case 'confirmed':
        return (label: 'Confirmed', fg: const Color(0xFF087D62), bg: const Color(0xFFE0F6EE));
      case 'in_cart':
        return (label: 'In cart', fg: const Color(0xFF1C64C4), bg: const Color(0xFFE5EFFC));
      case 'attention':
        return (label: 'Needs attention', fg: const Color(0xFFB54708), bg: const Color(0xFFFFF1E0));
      default:
        return (label: 'Awaiting confirmation', fg: const Color(0xFFB54708), bg: const Color(0xFFFFF4E0));
    }
  }

  IconData get _typeIcon => switch ('${data['type']}') {
    'appointment' => Icons.medical_services_rounded,
    'lab' => Icons.biotech_rounded,
    _ => Icons.medication_rounded,
  };

  void _open(BuildContext context) {
    final Widget? page = switch ('${data['action']}') {
      'appointments' => const ProfileHistoryPage(prescriptions: false),
      'lab_cart' => const LabCartPage(),
      'medicine_cart' => const MedicineCartPage(),
      _ => null,
    };
    if (page != null) {
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));
    }
  }

  String get _actionLabel => switch ('${data['action']}') {
    'appointments' => 'View my appointments',
    'lab_cart' => 'Open lab cart',
    'medicine_cart' => 'Open medicine cart',
    _ => 'Open',
  };

  @override
  Widget build(BuildContext context) {
    final appointment = data['appointment_data'];
    if (appointment is Map) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(children: [
          AppointmentSuccessCard(receipt: AppointmentReceipt.fromJson(Map<String, dynamic>.from(appointment))),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => _open(context), child: const Text('View my appointments')),
        ]),
      );
    }
    final status = _status;
    final rows = (data['rows'] as List? ?? const []).whereType<Map>().toList();
    final items = (data['items'] as List? ?? const []).map((e) => '$e').toList();
    final warnings = (data['warnings'] as List? ?? const []).map((e) => '$e').toList();
    final headline = '${data['headline'] ?? ''}';
    final subline = '${data['subline'] ?? ''}';
    final reference = data['reference'] as String?;
    final total = data['total'] as String?;
    final note = data['note'] as String?;

    return Container(
      margin: const EdgeInsets.fromLTRB(0, 2, 0, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2EEE9)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A5C49).withValues(alpha: .08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header band
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0FA37F), Color(0xFF087D62)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.check_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${data['title'] ?? 'Done'}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                      ),
                      if (reference != null)
                        Text(
                          'Ref. $reference',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: .85),
                            fontSize: 11.5,
                            letterSpacing: .3,
                          ),
                        ),
                    ],
                  ),
                ),
                ]),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: status.bg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.label,
                    style: TextStyle(
                      color: status.fg,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (headline.isNotEmpty)
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(_typeIcon, color: green, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              headline,
                              style: const TextStyle(
                                color: navy,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            if (subline.isNotEmpty)
                              Text(
                                subline,
                                style: const TextStyle(color: muted, fontSize: 12.5),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.medication_rounded, size: 17, color: green),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: const TextStyle(color: navy, fontSize: 13.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (rows.isNotEmpty) const Divider(height: 22, color: Color(0xFFE8F1EE)),
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(_icons['${row['icon']}'] ?? Icons.info_outline_rounded, size: 17, color: green),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 92,
                          child: Text(
                            '${row['label']}',
                            style: const TextStyle(color: muted, fontSize: 12.5),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '${row['value']}',
                            style: const TextStyle(color: navy, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (total != null)
                  Container(
                    margin: const EdgeInsets.only(top: 2, bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4FAF7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${data['total_label'] ?? 'Total'}',
                          style: const TextStyle(color: muted, fontSize: 12.5),
                        ),
                        const Spacer(),
                        Text(
                          total,
                          style: const TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                for (final w in warnings)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF6E8),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 16, color: Color(0xFFB54708)),
                        const SizedBox(width: 6),
                        Expanded(child: Text(w, style: const TextStyle(color: Color(0xFF7A3E06), fontSize: 12.5))),
                      ],
                    ),
                  ),
                if (note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(note, style: const TextStyle(color: muted, fontSize: 12, height: 1.35)),
                  ),
              ],
            ),
          ),
          if (data['action'] != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: OutlinedButton.icon(
                onPressed: () => _open(context),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(_actionLabel),
                style: OutlinedButton.styleFrom(
                  foregroundColor: green,
                  side: const BorderSide(color: green),
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
