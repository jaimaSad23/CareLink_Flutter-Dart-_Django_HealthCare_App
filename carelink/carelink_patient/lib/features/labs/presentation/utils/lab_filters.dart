import '../../domain/lab_models.dart';

List<String> labCategories(List<LabTest> tests) => [
  'All Tests',
  ...tests.map((test) => test.category).toSet(),
];

List<LabTest> filterLabTests(
  List<LabTest> tests,
  String category,
  String query,
) => tests
    .where(
      (test) =>
          (category == 'All Tests' || test.category == category) &&
          '${test.name} ${test.sampleType} ${test.category}'
              .toLowerCase()
              .contains(query),
    )
    .toList();

List<DiagnosticCenter> filterDiagnosticCenters(
  List<DiagnosticCenter> centers,
  String query,
) => centers
    .where(
      (center) =>
          '${center.name} ${center.address}'.toLowerCase().contains(query),
    )
    .toList();
