import 'package:flutter/material.dart';

import '../../../../core/widgets/patient_bottom_navigation.dart';

class DoctorBottomNavigation extends StatelessWidget {
  const DoctorBottomNavigation({super.key});

  @override
  Widget build(BuildContext context) => PatientBottomNavigation(
    selectedTab: 'Doctors',
  );
}
