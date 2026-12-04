import 'package:flutter/material.dart';

import '../../../../core/theme/medication_feature_theme.dart';
import '../../../labs/presentation/pages/lab_results_page.dart';
import '../../../my_medication/presentation/pages/my_medication_page.dart';
import '../../../upload_prescription/presentation/pages/upload_prescription_page.dart';
import '../../../../core/theme/carelink_colors.dart';

/// Medication and lab-results shortcuts.
class HomeQuickActions extends StatelessWidget {
  const HomeQuickActions({super.key});

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _ActionCard(
            icon: Icons.medication_outlined,
            label: 'Your\nMedication',
            destination: MyMedicationPage(),
          ),
        ),
        SizedBox(width: 8),
        Expanded(
          child: _ActionCard(
            icon: Icons.description_outlined,
            label: 'Upload\nPrescription',
            destination: UploadPrescriptionPage(),
          ),
        ),
        SizedBox(width: 8),
        Expanded(
          child: _ActionCard(
            icon: Icons.science_outlined,
            label: 'View Test\nResults',
            destination: LabResultsPage(),
          ),
        ),
      ],
    ),
  );
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.label,
    this.destination,
  });
  final IconData icon;
  final String label;
  final Widget? destination;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      splashColor: mintPressed.withValues(alpha: .30),
      highlightColor: mintPressed.withValues(alpha: .24),
      onTap: destination == null
          ? null
          : () {
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (_) => destination is LabResultsPage
                      ? destination!
                      : MedicationFeatureTheme(child: destination!),
                ),
              );
            },
      child: Ink(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
        decoration: BoxDecoration(
          color: mintSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: mint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: green, size: 23),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              style: const TextStyle(
                color: navy,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
            const Spacer(),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Icon(
                Icons.arrow_forward_rounded,
                color: destination == null ? muted : green,
                size: 17,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
