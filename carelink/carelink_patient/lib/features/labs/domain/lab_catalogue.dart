import 'lab_test.dart';
import 'diagnostic_center.dart';

class LabCatalogue {
  const LabCatalogue(this.tests, this.centers);
  final List<LabTest> tests;
  final List<DiagnosticCenter> centers;
}
