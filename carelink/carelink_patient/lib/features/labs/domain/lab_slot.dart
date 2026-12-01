class LabSlot {
  const LabSlot(this.id, this.dayOfWeek, this.startsAt);

  // ID of the recurring schedule, not a dated booking occurrence.
  final int id;
  final int dayOfWeek;
  final DateTime startsAt;

  factory LabSlot.fromJson(Map<String, dynamic> json) => LabSlot(
    json['weekly_slot_id'] as int,
    json['day_of_week'] as int,
    DateTime.parse(json['starts_at'] as String),
  );
}
