import 'package:flutter/material.dart';

import '../../../doctors/domain/doctor.dart';
import '../../../doctors/domain/doctor_slot.dart';
import '../../data/appointment_booking_service.dart';
import '../../domain/appointment_receipt.dart';

Future<AppointmentReceipt?> showAppointmentConfirmationDialog({
  required BuildContext context,
  required Doctor doctor,
  required DoctorSlot slot,
}) => showDialog<AppointmentReceipt>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _ConfirmationDialog(doctor: doctor, slot: slot),
);

class _ConfirmationDialog extends StatefulWidget {
  const _ConfirmationDialog({required this.doctor, required this.slot});
  final Doctor doctor;
  final DoctorSlot slot;

  @override
  State<_ConfirmationDialog> createState() => _ConfirmationDialogState();
}

class _ConfirmationDialogState extends State<_ConfirmationDialog> {
  static const green = Color(0xFF006B59);
  static const navy = Color(0xFF10183E);
  final note = TextEditingController();
  bool busy = false;
  String? errorMessage;

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> confirm() async {
    if (busy) return;
    setState(() { busy = true; errorMessage = null; });
    try {
      final receipt = await AppointmentBookingService.book(
        slotId: widget.slot.id,
        patientNote: note.text,
      );
      if (mounted) Navigator.of(context).pop(receipt);
    } catch (error) {
      if (mounted) setState(() => errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String get timeLabel {
    final parts = widget.slot.startTime.split(':');
    final hour = int.tryParse(parts.first) ?? 0;
    final minutes = parts.length > 1 ? parts[1] : '00';
    return '${hour % 12 == 0 ? 12 : hour % 12}:$minutes ${hour >= 12 ? 'PM' : 'AM'}';
  }

  Widget detail(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(children: [
      SizedBox(width: 88, child: Text(label, style: const TextStyle(color: Colors.black54))),
      Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
    ]),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    title: const Text('Confirm Consultation', style: TextStyle(color: navy)),
    content: SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        detail('Doctor', widget.doctor.fullName),
        detail('Day', widget.slot.dayOfWeek),
        detail('Time', timeLabel),
        detail('Mode', widget.slot.consultationType == 'video' ? 'Video Call' : 'Physical Visit'),
        detail('Fee', '৳ ${widget.doctor.consultationFee.toStringAsFixed(0)}'),
        const SizedBox(height: 10),
        TextField(
          controller: note,
          maxLines: 3,
          maxLength: 1000,
          enabled: !busy,
          decoration: const InputDecoration(
            labelText: 'Patient note (optional)',
            border: OutlineInputBorder(),
          ),
        ),
        const Text('This creates a pending appointment request.',
          style: TextStyle(fontSize: 12, color: Colors.black54)),
        if (errorMessage != null) ...[
          const SizedBox(height: 12),
          Text(errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 12)),
        ],
      ]),
    ),
    actions: [
      TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: green),
        onPressed: busy ? null : confirm,
        child: busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Text('Confirm Request'),
      ),
    ],
  );
}
