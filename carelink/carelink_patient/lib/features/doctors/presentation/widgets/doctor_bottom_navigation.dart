import 'package:flutter/material.dart';

import '../../../../core/widgets/patient_bottom_navigation.dart';

class DoctorBottomNavigation extends StatelessWidget {
  const DoctorBottomNavigation({super.key, required this.onUnavailableFeature});
  final ValueChanged<String> onUnavailableFeature;

  @override
  Widget build(BuildContext context) => PatientBottomNavigation(
    selectedTab: 'Doctors',
    onUnavailableFeature: onUnavailableFeature,
  );
}
