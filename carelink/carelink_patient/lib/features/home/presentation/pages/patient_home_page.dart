import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../widgets/home_header.dart';
import '../widgets/home_health_summary.dart';
import '../widgets/home_quick_actions.dart';
import '../widgets/home_sections.dart';
import '../widgets/home_health_tips.dart';

class PatientHomePage extends StatelessWidget {
  const PatientHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    void openAI() =>
        Navigator.of(context).pushReplacementNamed('/ai-assistant');

    return Scaffold(
      backgroundColor: pageBackground,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      const HomeHeader(),
                      const SizedBox(height: 12),
                      const HomeGreeting(),
                      const SizedBox(height: 12),
                      const HomeHealthSummary(),
                      const SizedBox(height: 12),
                      const HomeQuickActions(),
                      const SizedBox(height: 12),
                      const HomeAppointmentSection(),
                      const SizedBox(height: 12),
                      const HomeReminderSection(),
                      const SizedBox(height: 12),
                      HomeHealthTips(onOpenAI: openAI),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: PatientBottomNavigation(
          selectedTab: 'Home',
          onUnavailableFeature: (feature) => ScaffoldMessenger.of(context)
              .showSnackBar(
                SnackBar(content: Text('$feature will be connected later')),
              ),
        ),
      ),
    );
  }
}
