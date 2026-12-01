class LabTest {
  const LabTest({required this.id, required this.name, required this.category,
    required this.sampleType, required this.description, required this.preparation,
    required this.reportHours, required this.minFee});
  final int id;
  final int? reportHours;
  final String name, category, sampleType, description, preparation;
  final double minFee;
  factory LabTest.fromJson(Map<String, dynamic> j) => LabTest(
    id: j['id'] as int, name: j['name'] as String, category: j['category'] as String,
    sampleType: j['sample_type'] as String, description: j['description'] as String,
    preparation: j['preparation'] as String, reportHours: j['report_hours'] as int?,
    minFee: double.parse(j['min_fee'].toString()),
  );
}

class DiagnosticCenter {
  const DiagnosticCenter(this.id, this.name, this.address, this.isSample);
  final int id;
  final String name, address;
  final bool isSample;
  factory DiagnosticCenter.fromJson(Map<String, dynamic> j) => DiagnosticCenter(
    j['id'] as int, j['name'] as String, j['address'] as String, j['is_sample'] == true);
}

class LabCatalogue {
  const LabCatalogue(this.tests, this.centers);
  final List<LabTest> tests;
  final List<DiagnosticCenter> centers;
}

class LabOffering {
  const LabOffering(this.id, this.center, this.fee, this.homeCollection, this.homeFee);
  final int id;
  final DiagnosticCenter center;
  final double fee, homeFee;
  final bool homeCollection;
  factory LabOffering.fromJson(Map<String, dynamic> j) => LabOffering(
    j['id'] as int, DiagnosticCenter.fromJson(j['center'] as Map<String,dynamic>),
    double.parse(j['fee'].toString()), j['home_collection'] == true,
    double.parse(j['home_fee'].toString()));
}

class LabSlot {
  const LabSlot(this.id, this.startsAt);
  final int id;
  final DateTime startsAt;
  factory LabSlot.fromJson(Map<String, dynamic> j) => LabSlot(j['id'] as int,
    DateTime.parse(j['starts_at'] as String));
  // Always display Bangladesh appointment time, even when the phone is elsewhere.
  DateTime get dhaka => startsAt.toUtc().add(const Duration(hours: 6));
}

class LabBooking {
  const LabBooking({required this.id, required this.testName, required this.centerName,
    required this.startsAt, required this.collectionMethod, required this.address,
    required this.fee, required this.status, required this.statusLabel, required this.hasReport,
    required this.isSample, this.paymentStatus});
  final int id;
  final String testName, centerName, collectionMethod, address, status, statusLabel;
  final DateTime startsAt;
  final double fee;
  final bool hasReport, isSample;
  final String? paymentStatus;
  factory LabBooking.fromJson(Map<String, dynamic> j) => LabBooking(
    id: j['id'] as int, testName: j['test_name'] as String, centerName: j['center_name'] as String,
    startsAt: DateTime.parse(j['starts_at'] as String), collectionMethod: j['collection_method'] as String,
    address: j['address'] as String, fee: double.parse(j['fee'].toString()), status: j['status'] as String,
    statusLabel: j['status_label'] as String, hasReport: j['has_report'] == true,
    isSample: j['is_sample'] == true, paymentStatus: j['payment_status'] as String?);
}

class LabReport {
  const LabReport(this.filename, this.summary);
  final String filename, summary;
  factory LabReport.fromJson(Map<String,dynamic> j) => LabReport(j['filename'] as String,j['summary'] as String);
}
