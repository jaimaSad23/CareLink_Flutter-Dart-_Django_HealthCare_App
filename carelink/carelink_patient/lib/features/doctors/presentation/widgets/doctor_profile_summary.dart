import '../../../../core/network/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../domain/doctor.dart';

/// Doctor header card. Uses the Doctor object passed from the directory.
class DoctorProfileSummary extends StatelessWidget {
  const DoctorProfileSummary({super.key, required this.doctor});
  final Doctor doctor;
  static const navy = Color(0xFF10233B);
  static const green = Color(0xFF07845E);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [BoxShadow(color: Color(0x12006B59), blurRadius: 12)],
    ),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 100,
              width: 90,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFB9E5D5), width: 2),
                borderRadius: BorderRadius.circular(48),
              ),
              clipBehavior: Clip.antiAlias,
              child: doctor.photoUrl?.trim().isNotEmpty == true
                  ? Image(
                image: CachedNetworkImage(doctor.photoUrl!),
                      fit: BoxFit.cover,
                      errorBuilder: (_, error, _) => const Icon(
                        Icons.person_rounded,
                        size: 52,
                        color: green,
                      ),
                    )
                  : const Icon(Icons.person_rounded, size: 52, color: green),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctor.fullName,
                    style: const TextStyle(
                      fontSize: 20,
                      color: navy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    doctor.specialty,
                    style: const TextStyle(color: Colors.black54),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    doctor.qualifications,
                    style: const TextStyle(fontSize: 12.5, color: navy),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    doctor.hospital,
                    style: const TextStyle(fontSize: 12.5, color: navy),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: 12,
          runSpacing: 12,
          children: [
            Chip(
              label: Text(
                '৳ ${doctor.consultationFee.toStringAsFixed(0)} Consultation Fee',
              ),
            ),
            Chip(label: Text('${doctor.experienceYears}+ Years Experience')),
            const Chip(label: Text('Video / Clinic')),
          ],
        ),
      ],
    ),
  );
}
