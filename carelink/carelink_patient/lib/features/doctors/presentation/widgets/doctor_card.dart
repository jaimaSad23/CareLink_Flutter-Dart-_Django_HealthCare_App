import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/doctor.dart';
import 'doctor_avatar.dart';
import 'doctor_details.dart';
import 'doctor_consultation_info.dart';
import 'doctor_booking_button.dart';

/// A responsive doctor card. Only composes smaller reusable widgets.
class DoctorCard extends StatelessWidget {
  const DoctorCard({super.key, required this.doctor, required this.onBook});
  final Doctor doctor;
  final ValueChanged<Doctor> onBook;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 590;

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A5C49).withValues(alpha: 0.09),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            color: Colors.white.withValues(alpha: .9),
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onBook(doctor),
              child: Container(
                padding: const EdgeInsets.all(14),
                child: compact
                    ? _buildCompactDoctorCard(doctor)
                    : _buildWideDoctorCard(doctor),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWideDoctorCard(Doctor doctor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        DoctorAvatar(doctor: doctor, size: 122),
        const SizedBox(width: 17),
        Expanded(flex: 5, child: DoctorDetails(doctor: doctor)),
        const SizedBox(width: 12),
        Container(width: 1, height: 112, color: const Color(0xFFE9ECEF)),
        const SizedBox(width: 17),
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: DoctorConsultationInfo(doctor: doctor),
              ),
              const SizedBox(height: 8),
              DoctorBookingButton(doctor: doctor, onPressed: onBook),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactDoctorCard(Doctor doctor) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DoctorAvatar(doctor: doctor, size: 94),
            const SizedBox(width: 12),
            Expanded(child: DoctorDetails(doctor: doctor)),
            const Icon(Icons.favorite_border_rounded, color: muted, size: 21),
          ],
        ),
        const SizedBox(height: 13),
        const Divider(color: Color(0xFFF0F2F4), height: 1),
        const SizedBox(height: 11),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: DoctorConsultationInfo(doctor: doctor)),
            const SizedBox(width: 6),
            DoctorBookingButton(doctor: doctor, onPressed: onBook),
          ],
        ),
      ],
    );
  }
}
