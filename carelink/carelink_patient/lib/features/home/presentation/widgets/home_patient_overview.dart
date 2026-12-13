import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/patient_account.dart';
import '../../../../core/network/medication_api_client.dart';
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
              HomeCard(child: LinearProgressIndicator(color: green)),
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
                    Text(
                      snapshot.error is ApiException
                          ? (snapshot.error as ApiException).message
                          : 'Could not load patient information.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: navy),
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
