class LabBooking {
  const LabBooking({
    required this.id,
    required this.testName,
    required this.centerName,
    required this.startsAt,
    required this.collectionMethod,
    required this.address,
    required this.fee,
    required this.status,
    required this.statusLabel,
    required this.hasReport,
    required this.isSample,
    this.paymentStatus,
    this.adminMessage,
  });

  final int id;
  final String testName;
  final String centerName;
  final String collectionMethod;
  final String address;
  final String status;
  final String statusLabel;
  final DateTime startsAt;
  final double fee;
  final bool hasReport;
  final bool isSample;
  final String? paymentStatus;

  /// Latest message sent from the CareLink admin portal, if any.
  final String? adminMessage;

  factory LabBooking.fromJson(Map<String, dynamic> json) => LabBooking(
    id: json['id'] as int,
    testName: json['test_name'] as String,
    centerName: json['center_name'] as String,
    startsAt: DateTime.parse(json['starts_at'] as String),
    collectionMethod: json['collection_method'] as String,
    address: json['address'] as String,
    fee: double.parse(json['fee'].toString()),
    status: json['status'] as String,
    statusLabel: json['status_label'] as String,
    hasReport: json['has_report'] == true,
    isSample: json['is_sample'] == true,
    paymentStatus: json['payment_status'] as String?,
    adminMessage: json['admin_message'] as String?,
  );
}
