import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/doctor.dart';

class DoctorDetails extends StatelessWidget {
  const DoctorDetails({super.key, required this.doctor});
  final Doctor doctor;
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          doctor.fullName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: navy,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          doctor.specialty,
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        const SizedBox(height: 8),
        _infoLine(Icons.workspace_premium_outlined, doctor.qualifications),
        const SizedBox(height: 4),
        _infoLine(Icons.apartment_outlined, doctor.hospital),
      ],
    );
  }

  Widget _infoLine(IconData icon, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: muted),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: muted, fontSize: 11.5, height: 1.3),
          ),
        ),
      ],
    );
  }
}
