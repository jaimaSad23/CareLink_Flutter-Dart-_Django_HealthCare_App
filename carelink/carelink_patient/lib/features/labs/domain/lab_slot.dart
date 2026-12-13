class LabSlot {
  const LabSlot(this.id, this.dayOfWeek, this.startTime);

  // Recurring schedule rule, with no concrete date until confirmation.
  final int id;
  final int dayOfWeek;
  final String startTime;

  factory LabSlot.fromJson(Map<String, dynamic> json) => LabSlot(
    json['weekly_slot_id'] as int,
    json['day_of_week'] as int,
    json['start_time'] as String,
  );
}
