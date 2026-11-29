// prescription_banner.dart
// The "Order Medicines Easily" banner. The Upload Prescription button is a DUMMY button
// (the real upload page is made by another team member and will be connected at the end).

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../utils/helpers.dart';

class PrescriptionBanner extends StatelessWidget {
  const PrescriptionBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // light green fade from the left to the right, like the design
        gradient: const LinearGradient(colors: [Colors.white, mint]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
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
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Upload your prescription and get the right medicines, safely delivered.',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                  ],
                ),
              ),
              // Phone + prescription picture (its edges are transparent, so it blends into the banner)
              Flexible(
                child: Image.asset(
                  'assets/images/medicine_banner_bg.png',
                  width: 130,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => showDummyMessage(
              context,
              'Upload Prescription will be connected later',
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
        ],
      ),
    );
  }
}
