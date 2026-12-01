class LabReport {
  const LabReport(this.filename, this.summary);

  final String filename;
  final String summary;

  factory LabReport.fromJson(Map<String, dynamic> json) => LabReport(
    json['filename'] as String,
    json['summary'] as String,
  );
}
