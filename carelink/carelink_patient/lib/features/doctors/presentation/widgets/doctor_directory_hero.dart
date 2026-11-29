import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

/// Hero section of the Find a Doctor screen.
class DoctorDirectoryHero extends StatelessWidget {
  const DoctorDirectoryHero({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Stethoscope image on the right
        Positioned(
          right: 0,
          top: 0,
          child: Container(
            width: 140,
            height: 120,
            decoration: BoxDecoration(
              color: const Color(0xFFDDF7EB),
              borderRadius: BorderRadius.circular(70),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(70),
              child: Image.asset(
                'assets/images/hero_stethoscope.jpg',
                width: 140,
                height: 120,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  debugPrint('Stethoscope image error: $error');

                  return Icon(
                    Icons.medical_services_outlined,
                    size: 74,
                    color: green.withValues(alpha: 0.25),
                  );
                },
              ),
            ),
          ),
        ),

        // Find a Doctor title and description
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Find a Doctor',
                style: TextStyle(
                  color: navy,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(height: 5),
              const SizedBox(
                width: 270,
                child: Text(
                  'Consult experienced and trusted doctors, online or in person.',
                  style: TextStyle(fontSize: 14.5, color: muted, height: 1.45),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
