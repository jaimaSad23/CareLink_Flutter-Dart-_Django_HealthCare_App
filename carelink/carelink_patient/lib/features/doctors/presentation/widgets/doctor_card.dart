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
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0A5C49).withValues(alpha: 0.09),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            color: const Color(0xE5EAF9F1),
            borderRadius: BorderRadius.circular(26),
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
            DoctorAvatar(doctor: doctor, size: 102),
            const SizedBox(width: 12),
            Expanded(child: DoctorDetails(doctor: doctor)),
            const Icon(Icons.favorite_border_rounded, color: muted, size: 21),
          ],
        ),
        const SizedBox(height: 13),
        const Divider(color: Color(0xFFF0F2F4), height: 1),
        const SizedBox(height: 11),
        LayoutBuilder(builder: (context, constraints) {
          final details = DoctorConsultationInfo(doctor: doctor);
          final action = DoctorBookingButton(doctor: doctor, onPressed: onBook);
          return constraints.maxWidth < 300 || MediaQuery.textScalerOf(context).scale(14) > 18
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [details, const SizedBox(height: 10), action])
              : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: details), const SizedBox(width: 6), action]);
        }),
      ],
    );
  }
}
