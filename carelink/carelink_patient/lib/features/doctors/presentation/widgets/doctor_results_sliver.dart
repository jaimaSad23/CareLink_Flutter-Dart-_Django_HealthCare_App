import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

import '../../domain/doctor.dart';
import '../utils/doctor_filters.dart';
import 'doctor_card.dart';
import '../../../../core/widgets/carelink_skeleton.dart';

/// Sliver that owns loading, errors, empty state and rendered doctor cards.
class DoctorResultsSliver extends StatelessWidget {
  const DoctorResultsSliver({
    super.key,
    required this.doctorsFuture,
    required this.searchText,
    required this.selectedSpecialty,
    required this.sortBy,
    required this.onRetry,
    required this.onBook,
  });

  final Future<List<Doctor>> doctorsFuture;
  final String searchText;
  final String selectedSpecialty;
  final String sortBy;
  final VoidCallback onRetry;
  final ValueChanged<Doctor> onBook;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Doctor>>(
      future: doctorsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: CareLinkSkeleton(cards: 3, cardHeight: 150),
          );
        }

        if (snapshot.hasError) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Icons.wifi_off_rounded, color: muted, size: 40),
                  const SizedBox(height: 12),
                  const Text(
                    'Unable to load doctors',
                    style: TextStyle(color: navy, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Try Again'),
                  ),
                ],
              ),
            ),
          );
        }

        final doctors = filterDoctors(
          snapshot.data ?? [],
          searchText: searchText,
          selectedSpecialty: selectedSpecialty,
          sortBy: sortBy,
        );

        if (doctors.isEmpty) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(35),
              child: Center(
                child: Text(
                  'No doctors found for your search.',
                  style: TextStyle(color: muted),
                ),
              ),
            ),
          );
        }

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          sliver: SliverList.builder(
            itemCount: doctors.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DoctorCard(doctor: doctors[index], onBook: onBook),
              );
            },
          ),
        );
      },
    );
  }
}
