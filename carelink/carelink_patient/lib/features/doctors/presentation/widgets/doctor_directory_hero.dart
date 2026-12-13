import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class DoctorDirectoryHero extends StatelessWidget {
  const DoctorDirectoryHero({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        const Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Find a Doctor', style: TextStyle(color: navy,
              fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -.7)),
            SizedBox(height: 6),
            Text('Consult experienced doctors, online or in person.',
              style: TextStyle(fontSize: 14, color: muted, height: 1.45)),
          ],
        )),
        const SizedBox(width: 10),
        Flexible(child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Image.asset('assets/images/hero_stethoscope.jpg',
            width: 142, height: 102, fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.medical_services_outlined,
              size: 54, color: green)),
        )),
      ],
    ),
  );
}
