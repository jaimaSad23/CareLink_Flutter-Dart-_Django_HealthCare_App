import 'package:flutter/material.dart';

import '../../../../core/theme/medication_feature_theme.dart';
import '../../../my_medication/presentation/pages/my_medication_page.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/carelink_ui.dart';
import '../pages/profile_support_pages.dart';
import '../pages/emergency_help_page.dart';
import 'home_upcoming_appointment.dart';

class HomeCard extends StatelessWidget {
  const HomeCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: GlassCard(padding: const EdgeInsets.all(16), child: child),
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
  Widget build(BuildContext context) => SectionTitle(
    title: title,
    icon: icon,
    action: onViewAll == null ? null : 'View all',
    onAction: onViewAll,
  );
}

class HomeAppointmentSection extends StatelessWidget {
  const HomeAppointmentSection({super.key, required this.onBook});

  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) => HomeCard(
    child: Column(
      children: [
        HomeSectionHeading(
          icon: Icons.event_available_outlined,
          title: 'Appointments',
          onViewAll: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => const ProfileHistoryPage(prescriptions: false),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const HomeUpcomingAppointment(),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: heroGradient,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Schedule your appointment',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Book a doctor consultation or a lab test in a few taps.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .82),
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: const Color(0xE5EAF9F1),
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: onBook,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.event_available_rounded,
                                color: green,
                                size: 18,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Book now',
                                style: TextStyle(
                                  color: tealDeep,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: green,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  'assets/images/home_appointment_art.png',
                  width: 108,
                  height: 116,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.event_note_rounded, color: Colors.white, size: 40,
                  ),
                ),
              ),
            ],
          ),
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
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: BoxDecoration(
      gradient: brandGradient,
      borderRadius: BorderRadius.circular(30),
      boxShadow: [
        BoxShadow(
          color: green.withValues(alpha: .28),
          blurRadius: 12,
          offset: const Offset(0, 5),
        ),
      ],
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
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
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
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconBadge(icon: Icons.alarm_rounded, size: 46, filled: true),
          const SizedBox(width: 10),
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
          const SizedBox(width: 6),
          if (MediaQuery.sizeOf(context).width >= 375 &&
              MediaQuery.textScalerOf(context).scale(14) <= 18)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset('assets/images/home_reminder_art.png',
                width: 82, height: 110, fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Home tile that opens Emergency Help (999 and family emergency numbers).
class HomeEmergencySection extends StatelessWidget {
  const HomeEmergencySection({super.key});

  @override
  Widget build(BuildContext context) => HomeCard(
    child: Column(
      children: [
        const HomeSectionHeading(
          icon: Icons.emergency_outlined,
          title: 'Emergency Help',
        ),
        const SizedBox(height: 14),
        Material(
          color: danger,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const EmergencyHelpPage(),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.call_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Call 999 or your family',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'One tap to call emergency services or a family emergency contact.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
