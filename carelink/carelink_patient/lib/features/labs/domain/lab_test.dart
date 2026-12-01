class LabTest {
  const LabTest({
    required this.id,
    required this.name,
    required this.category,
    required this.sampleType,
    required this.description,
    required this.preparation,
    required this.reportHours,
    required this.minFee,
  });

  final int id;
  final int? reportHours;
  final String name;
  final String category;
  final String sampleType;
  final String description;
  final String preparation;
  final double minFee;

  factory LabTest.fromJson(Map<String, dynamic> json) => LabTest(
    id: json['id'] as int,
    name: json['name'] as String,
    category: json['category'] as String,
    sampleType: json['sample_type'] as String,
    description: json['description'] as String,
    preparation: json['preparation'] as String,
    reportHours: json['report_hours'] as int?,
    minFee: double.parse(json['min_fee'].toString()),
  );
}
