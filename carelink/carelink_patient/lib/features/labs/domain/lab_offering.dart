import 'diagnostic_center.dart';

class LabOffering {
  const LabOffering(
    this.id,
    this.center,
    this.fee,
    this.homeCollection,
    this.homeFee,
  );

  final int id;
  final DiagnosticCenter center;
  final double fee;
  final double homeFee;
  final bool homeCollection;

  factory LabOffering.fromJson(Map<String, dynamic> json) => LabOffering(
    json['id'] as int,
    DiagnosticCenter.fromJson(json['center'] as Map<String, dynamic>),
    double.parse(json['fee'].toString()),
    json['home_collection'] == true,
    double.parse(json['home_fee'].toString()),
  );
}
