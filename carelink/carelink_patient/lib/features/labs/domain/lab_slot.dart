class LabSlot {
  const LabSlot(this.id, this.startsAt);

  final int id;
  final DateTime startsAt;

  factory LabSlot.fromJson(Map<String, dynamic> json) => LabSlot(
    json['id'] as int,
    DateTime.parse(json['starts_at'] as String),
  );

  // Always display Bangladesh appointment time, even when the phone is elsewhere.
  DateTime get dhaka => startsAt.toUtc().add(const Duration(hours: 6));
}
