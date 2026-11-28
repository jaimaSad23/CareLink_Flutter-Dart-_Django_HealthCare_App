/// One recurring weekly appointment slot returned by Django.
class DoctorSlot {
  const DoctorSlot({
    required this.id,
    required this.doctorId,
    required this.dayOfWeek,
    required this.startTime,
    required this.consultationType,
    this.endTime,
  });

  final int id;
  final int doctorId;
  final String dayOfWeek;
  final String startTime;
  final String? endTime;
  final String consultationType;

  factory DoctorSlot.fromJson(Map<String, dynamic> json) {
    int number(dynamic value) =>
        value is num ? value.toInt() : int.parse(value.toString());
    return DoctorSlot(
      id: number(json['id']),
      doctorId: number(json['doctor_id']),
      dayOfWeek: json['day_of_week']?.toString() ?? '',
      startTime: json['start_time']?.toString() ?? '',
      endTime: json['end_time']?.toString(),
      consultationType: json['consultation_type']?.toString() ?? '',
    );
  }
}
