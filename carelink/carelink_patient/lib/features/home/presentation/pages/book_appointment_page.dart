import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../widgets/appointment_option_card.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

class BookAppointmentPage extends StatelessWidget {
  const BookAppointmentPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: CareLinkAppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: navy,
        title: const Text('Book an Appointment'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'How can we help you?',
                  style: TextStyle(
                    color: navy,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Choose the type of appointment you need.',
                  style: TextStyle(color: muted, fontSize: 14),
                ),
                const SizedBox(height: 24),
                AppointmentOptionCard(
                  icon: Icons.person_search_outlined,
                  title: 'Book Doctor Appointment',
                  description: 'Find a doctor and select a consultation time.',
                  onTap: () => Navigator.of(context).pop('/doctors'),
                ),
                const SizedBox(height: 14),
                AppointmentOptionCard(
                  icon: Icons.science_outlined,
                  title: 'Book Lab Test Appointment',
                  description:
                      'Choose a diagnostic test, center and available time.',
                  onTap: () => Navigator.of(context).pop('/labs'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
