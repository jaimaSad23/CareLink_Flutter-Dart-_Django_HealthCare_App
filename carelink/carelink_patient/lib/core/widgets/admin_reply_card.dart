import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/carelink_colors.dart';

/// Message (and optional video link) sent by the CareLink team from the
/// admin portal, shown on the matching appointment, lab or prescription card.
class AdminReplyCard extends StatelessWidget {
  const AdminReplyCard({super.key, this.message, this.meetingLink});

  final String? message;
  final String? meetingLink;

  static Future<void> openLink(BuildContext context, String link) async {
    final uri = Uri.tryParse(link);
    var opened = false;
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the video call link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = message?.trim() ?? '';
    final link = meetingLink?.trim() ?? '';
    if (text.isEmpty && link.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: mint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.forum_outlined, color: green, size: 18),
              SizedBox(width: 6),
              Text(
                'Message from CareLink',
                style: TextStyle(
                  color: green,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (text.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              text,
              style: const TextStyle(color: navy, fontSize: 13.5, height: 1.4),
            ),
          ],
          if (link.isNotEmpty) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => openLink(context, link),
              icon: const Icon(Icons.videocam_rounded, size: 20),
              label: const Text('Join video consultation'),
            ),
          ],
        ],
      ),
    );
  }
}
