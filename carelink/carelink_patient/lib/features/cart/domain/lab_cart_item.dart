class LabCartItem {
  const LabCartItem({
    required this.id,
    required this.slotId,
    required this.testName,
    required this.centerName,
    required this.startsAt,
    required this.collectionMethod,
    required this.address,
    required this.fee,
    required this.collectionFee,
    required this.total,
    required this.available,
    required this.issue,
    required this.isSample,
    this.justAdded = false,
  });
  final int id, slotId;
  final String testName, centerName, collectionMethod, address, issue;
  final DateTime startsAt;
  final double fee, collectionFee, total;
  final bool available, isSample, justAdded;
  factory LabCartItem.fromJson(Map<String, dynamic> j) => LabCartItem(
    id: j['id'] as int,
    slotId: j['slot_id'] as int,
    testName: j['test_name'] as String,
    centerName: j['center_name'] as String,
    startsAt: DateTime.parse(j['starts_at'] as String),
    collectionMethod: j['collection_method'] as String,
    address: j['address'] as String,
    fee: double.parse(j['fee'].toString()),
    collectionFee: double.parse(j['collection_fee'].toString()),
    total: double.parse(j['total'].toString()),
    available: j['available'] == true,
    issue: j['issue'] as String,
    isSample: j['is_sample'] == true,
    justAdded: j['just_added'] == true,
  );
}
