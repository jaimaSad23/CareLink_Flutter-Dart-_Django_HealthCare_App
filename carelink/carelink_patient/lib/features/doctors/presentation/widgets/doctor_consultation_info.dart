import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/doctor.dart';

class DoctorConsultationInfo extends StatelessWidget {
  const DoctorConsultationInfo({super.key, required this.doctor});
  final Doctor doctor;
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(radius: 4, backgroundColor: Color(0xFF13BA91)),
              SizedBox(width: 6),
              Text(
                'View Available Slots',
                style: TextStyle(color: green, fontSize: 10.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 11),
        const Row(
          children: [
            Icon(Icons.videocam_outlined, size: 17, color: muted),
            SizedBox(width: 6),
            Text(
              'Online Consultation',
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
        ),
        const SizedBox(height: 5),
        const Row(
          children: [
            Icon(Icons.location_on_outlined, size: 17, color: muted),
            SizedBox(width: 6),
            Text(
              'In-clinic Consultation',
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '৳ ${doctor.consultationFee.toStringAsFixed(0)}',
          style: const TextStyle(
            color: green,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
