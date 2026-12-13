// prescription_banner.dart
// Opens the integrated prescription feature.

import 'package:flutter/material.dart';

import '../../../../core/theme/medication_feature_theme.dart';
import '../../../my_medication/presentation/pages/my_medication_page.dart';
import '../../../upload_prescription/presentation/pages/upload_prescription_page.dart';

import '../../../../core/theme/carelink_colors.dart';

class PrescriptionBanner extends StatelessWidget {
  const PrescriptionBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // light green fade from the left to the right, like the design
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF0FFFFFF), Color(0xD0CDEFE2)]),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x1F0A5C49), blurRadius: 18, offset: Offset(0, 7))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Order Medicines Easily',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Upload a prescription, review the extracted medicines and save them to Your Medication.',
                      style: TextStyle(fontSize: 14, color: muted),
                    ),
                  ],
                ),
              ),
              // Phone + prescription picture (its edges are transparent, so it blends into the banner)
              Flexible(
                child: Image.asset(
                  'assets/images/medicine_banner_bg.png',
                  width: 150,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(Icons.receipt_long_outlined, color: green, size: 54),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => const MedicationFeatureTheme(
                      child: UploadPrescriptionPage(),
                    ),
                  ),
                ),
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text('Upload Prescription')),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward, size: 18),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        const MedicationFeatureTheme(child: MyMedicationPage()),
                  ),
                ),
            icon: const Icon(Icons.medication_outlined, color: green, size: 18),
            label: const Text(
              'Your Medication',
              style: TextStyle(color: green),
            ),
          ),
        ],
      ),
    );
  }
}
