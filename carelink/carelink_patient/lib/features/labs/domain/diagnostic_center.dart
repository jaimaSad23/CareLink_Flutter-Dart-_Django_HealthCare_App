class DiagnosticCenter {
  const DiagnosticCenter(this.id, this.name, this.address, this.isSample);

  final int id;
  final String name;
  final String address;
  final bool isSample;

  factory DiagnosticCenter.fromJson(Map<String, dynamic> json) =>
      DiagnosticCenter(
        json['id'] as int,
        json['name'] as String,
        json['address'] as String,
        json['is_sample'] == true,
      );
}
