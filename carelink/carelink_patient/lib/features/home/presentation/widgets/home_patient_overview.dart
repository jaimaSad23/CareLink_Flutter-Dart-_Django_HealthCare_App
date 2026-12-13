import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/patient_account.dart';
import 'home_header.dart';
import 'home_health_summary.dart';
import 'home_sections.dart';

class HomePatientOverview extends StatelessWidget {
  const HomePatientOverview({
    super.key,
    required this.accountFuture,
    required this.onRetry,
  });

  final Future<PatientAccount> accountFuture;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PatientAccount>(
      future: accountFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Column(
            children: [
              HomeGreeting(displayName: 'Welcome'),
              SizedBox(height: 12),
              HomeCard(child: Column(children: [
                LinearProgressIndicator(color: green),
                SizedBox(height: 10),
                Text('Connecting to CareLink… The server may be waking up.',
                  textAlign: TextAlign.center, style: TextStyle(color: muted)),
              ])),
            ],
          );
        }
        final account = snapshot.data;
        if (snapshot.hasError || account == null) {
          return Column(
            children: [
              const HomeGreeting(displayName: 'Welcome'),
              const SizedBox(height: 12),
              HomeCard(
                child: Column(
                  children: [
                    const Text(
                      'CareLink could not connect. Check your internet or try again.',
                      style: TextStyle(color: navy),
                    ),
                    TextButton(onPressed: onRetry, child: const Text('Retry')),
                  ],
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            HomeGreeting(displayName: account.displayName),
            const SizedBox(height: 12),
            HomeHealthSummary(account: account),
          ],
        );
      },
    );
  }
}
