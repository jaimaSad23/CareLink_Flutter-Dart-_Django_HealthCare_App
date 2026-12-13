import '../../../../core/network/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/medication_api_client.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/utils/schedule_format.dart';
import '../../../../core/widgets/admin_reply_card.dart';

/// The patient's next pending or confirmed appointment, shown on Home:
/// doctor, consultation type, weekday and time (as in the CareLink design).
class HomeUpcomingAppointment extends StatefulWidget {
  const HomeUpcomingAppointment({super.key});

  @override
  State<HomeUpcomingAppointment> createState() =>
      _HomeUpcomingAppointmentState();
}

class _HomeUpcomingAppointmentState extends State<HomeUpcomingAppointment> {
  late final Future<Map<String, dynamic>?> _next = _load();

  Future<Map<String, dynamic>?> _load() async {
    try {
      final data =
          await ApiClient().get('/api/patient/profile/appointments/')
              as Map<String, dynamic>;
      final rows = (data['results'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((r) => r['status'] == 'confirmed' || r['status'] == 'pending')
          .toList();
      if (rows.isEmpty) return null;
      // Confirmed visits first, then the most recently requested one.
      rows.sort((a, b) {
        if (a['status'] != b['status']) {
          return a['status'] == 'confirmed' ? -1 : 1;
        }
        return '${b['created_at']}'.compareTo('${a['created_at']}');
      });
      return rows.first;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _next,
    builder: (context, snapshot) {
      final row = snapshot.data;
      if (row == null) return const SizedBox.shrink();
      final card = row['patient_card'] is Map
          ? Map<String, dynamic>.from(row['patient_card'] as Map)
          : const <String, dynamic>{};
      final day = '${row['day_of_week'] ?? card['day_of_week'] ?? ''}';
      final time = clock12('${row['time'] ?? card['time'] ?? ''}');
      final video =
          (row['consultation_type'] ?? card['mode'] ?? card['consultation_type']) ==
          'video';
      final link = row['meeting_link'] as String?;
      final photo = row['doctor_photo'] as String?;
      final status = '${row['status']}';
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 62,
                      height: 66,
                      color: mint,
                      child: photo == null || photo.isEmpty
                          ? const Icon(Icons.person_rounded, color: green, size: 34)
                          : Image(
                image: CachedNetworkImage(photo),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.person_rounded,
                                color: green,
                                size: 34,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${row['doctor'] ?? 'Doctor'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: navy,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${video ? 'Video consultation' : 'In-clinic consultation'}'
                          '${status == 'pending' ? ' · awaiting confirmation' : ''}',
                          style: const TextStyle(color: muted, fontSize: 12.5),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.event_available_outlined,
                              color: green,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                day,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: navy,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 14,
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              color: cardBorder,
                            ),
                            const Icon(
                              Icons.schedule_rounded,
                              color: green,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              time,
                              style: const TextStyle(
                                color: navy,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: mint,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: link == null || link.isEmpty
                          ? () => ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  video
                                      ? 'The video link will appear here once the clinic confirms.'
                                      : 'In-clinic visit at ${row['hospital'] ?? 'the hospital'}.',
                                ),
                              ),
                            )
                          : () => AdminReplyCard.openLink(context, link),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(
                          video
                              ? Icons.videocam_outlined
                              : Icons.local_hospital_outlined,
                          color: green,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              AdminReplyCard(message: row['admin_message'] as String?),
            ],
          ),
        ),
      );
    },
  );
}
