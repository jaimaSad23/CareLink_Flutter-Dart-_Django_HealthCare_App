import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/admin_reply_card.dart';
import '../../domain/lab_models.dart';
import '../utils/lab_formatters.dart';
import 'lab_panel.dart';

class LabBookingCard extends StatelessWidget {
  const LabBookingCard({
    super.key,
    required this.booking,
    required this.onDownload,
    required this.onViewReport,
  });

  final LabBooking booking;
  final VoidCallback onDownload;
  final VoidCallback onViewReport;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: LabPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                        booking.testName,
                        style: const TextStyle(
                          color: navy,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        booking.centerName,
                        style: const TextStyle(color: muted),
                      ),
                      Text(
                        labConfirmedWhen(context, booking.startsAt),
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  label: Text(booking.statusLabel),
                  backgroundColor: booking.status == 'completed'
                      ? mint
                      : const Color(0xFFFFF3DC),
                ),
                Text(
                  labMoney(booking.fee),
                  style: const TextStyle(
                    color: green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (booking.isSample)
                  const Text(
                    'Center confirmation required',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
              ],
            ),
            if (booking.paymentStatus != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  booking.paymentStatus == 'test_recorded'
                      ? 'Payment method recorded; payment due.'
                      : 'Payment due.',
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
              ),
            if (booking.hasReport)
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: onDownload,
                    icon: const Icon(Icons.download),
                    label: const Text('Download PDF'),
                  ),
                  FilledButton.icon(
                    onPressed: onViewReport,
                    style: FilledButton.styleFrom(backgroundColor: green),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('View Report'),
                  ),
                ],
              )
            else if (booking.status == 'processing')
              const Text(
                'Sample collected. Report is being prepared.',
                style: TextStyle(color: muted),
              )
            else if (booking.status == 'pending')
              const Text(
                'Waiting for approval.',
                style: TextStyle(color: muted),
              ),
            AdminReplyCard(message: booking.adminMessage),
          ],
        ),
      ),
    );
  }
}
