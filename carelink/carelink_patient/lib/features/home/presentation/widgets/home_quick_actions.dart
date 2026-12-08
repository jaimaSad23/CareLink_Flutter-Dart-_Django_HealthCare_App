import 'package:flutter/material.dart';

import '../../../../core/theme/medication_feature_theme.dart';
import '../../../labs/presentation/pages/lab_results_page.dart';
import '../../../my_medication/presentation/pages/my_medication_page.dart';
import '../../../upload_prescription/presentation/pages/upload_prescription_page.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/carelink_ui.dart';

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
  Widget build(BuildContext context) => GlassCard(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
    radius: 20,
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
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconBadge(icon: icon, size: 42, filled: true),
        const SizedBox(height: 10),
        Text(
          label,
          style: const TextStyle(
            color: navy,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: mint,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              Icons.arrow_forward_rounded,
              color: destination == null ? muted : green,
              size: 16,
            ),
          ),
        ),
      ],
    ),
  );
}
