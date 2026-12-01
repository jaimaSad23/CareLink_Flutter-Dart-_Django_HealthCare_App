import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import 'lab_panel.dart';
import '../utils/lab_links.dart';

class DiagnosticCenterCard extends StatelessWidget {
  const DiagnosticCenterCard({super.key, required this.center});

  final DiagnosticCenter center;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LabPanel(
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: mint,
              foregroundColor: green,
              child: Icon(
                Icons.local_hospital_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    center.name,
                    style: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    center.address,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () =>
                  openCenterMap(context, center),
              icon: const Icon(
                Icons.location_on_outlined,
                size: 17,
              ),
              label: const Text('Map'),
            ),
          ],
        ),
      ),
    );
  }
}
