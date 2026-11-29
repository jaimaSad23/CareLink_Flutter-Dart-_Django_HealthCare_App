import 'package:flutter/material.dart';

import '../../../../core/theme/medication_feature_theme.dart';
import '../../../my_medication/presentation/pages/my_medication_page.dart';
import '../../../../core/theme/carelink_colors.dart';

class HomeCard extends StatelessWidget {
  const HomeCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: cardBorder),
      boxShadow: [
        BoxShadow(
          color: green.withValues(alpha: 0.04),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

class HomeSectionHeading extends StatelessWidget {
  const HomeSectionHeading({
    super.key,
    required this.icon,
    required this.title,
    this.onViewAll,
  });
  final IconData icon;
  final String title;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: green, size: 23),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            color: navy,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(width: 4),
      if (onViewAll == null)
        const Text('View All  →', style: TextStyle(color: muted, fontSize: 11))
      else
        TextButton(
          onPressed: onViewAll,
          style: TextButton.styleFrom(
            foregroundColor: green,
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          child: const Text('View All  →', style: TextStyle(fontSize: 11)),
        ),
    ],
  );
}

class HomeAppointmentSection extends StatelessWidget {
  const HomeAppointmentSection({super.key});

  @override
  Widget build(BuildContext context) => const HomeCard(
    child: Column(
      children: [
        HomeSectionHeading(
          icon: Icons.event_available_outlined,
          title: 'Upcoming Appointment',
        ),
        Divider(color: cardBorder),
        SizedBox(height: 10),
        CircleAvatar(
          radius: 33,
          backgroundColor: mint,
          child: Icon(Icons.event_note_rounded, size: 34, color: green),
        ),
        SizedBox(height: 12),
        Text(
          'No Upcoming Appointments',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: navy,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 5),
        Text(
          'You don’t have any appointments scheduled yet.',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted, fontSize: 12),
        ),
        SizedBox(height: 4),
        Text(
          'Sample appointment preview',
          style: TextStyle(color: muted, fontSize: 10),
        ),
        SizedBox(height: 12),
        _DisplayPill(
          label: 'Book an Appointment',
          icon: Icons.event_available_outlined,
        ),
      ],
    ),
  );
}

class _DisplayPill extends StatelessWidget {
  const _DisplayPill({required this.label, this.icon});
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: green,
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 7),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 6),
        const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 15),
      ],
    ),
  );
}

class HomeReminderSection extends StatelessWidget {
  const HomeReminderSection({super.key});

  @override
  Widget build(BuildContext context) => HomeCard(
    child: Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: mint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: Color(0xFFCCF2E5),
            child: Icon(Icons.medication_outlined, color: green, size: 25),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Medicine Reminder',
                  style: TextStyle(
                    color: green,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Manage your medicine reminders',
                  style: TextStyle(
                    color: navy,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'View your saved medication and dose times.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                SizedBox(height: 4),
                SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(30),
                  onTap: () =>
                      Navigator.of(context, rootNavigator: true).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const MedicationFeatureTheme(
                            child: MyMedicationPage(),
                          ),
                        ),
                      ),
                  child: const _DisplayPill(label: 'Check Details'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
