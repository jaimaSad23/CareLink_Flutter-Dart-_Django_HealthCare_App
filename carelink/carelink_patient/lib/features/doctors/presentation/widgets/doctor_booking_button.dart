import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/doctor.dart';

class DoctorBookingButton extends StatelessWidget {
  const DoctorBookingButton({
    super.key,
    required this.doctor,
    required this.onPressed,
  });
  final Doctor doctor;
  final ValueChanged<Doctor> onPressed;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ElevatedButton(
        onPressed: () => onPressed(doctor),
        style: ElevatedButton.styleFrom(
          backgroundColor: green,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Book Appointment',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            SizedBox(width: 7),
            Icon(Icons.arrow_forward_rounded, size: 16),
          ],
        ),
      ),
    );
  }
}
