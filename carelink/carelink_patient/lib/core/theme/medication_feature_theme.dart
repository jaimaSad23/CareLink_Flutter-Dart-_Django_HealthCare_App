import 'package:flutter/material.dart';

/// Compatibility wrapper; medication and prescription routes inherit the
/// same CareLink theme as the rest of the application.
class MedicationFeatureTheme extends StatelessWidget {
  const MedicationFeatureTheme({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}
