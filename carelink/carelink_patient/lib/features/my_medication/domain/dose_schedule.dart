// ==================================================
// MODEL: DoseSchedule
// PURPOSE: One time of day a medicine is taken, e.g. Morning 08:00.
// MATCHES: Django DoseSchedule  →  {"id": 70, "time_of_day": "morning", "dose_time": "08:00"}
// ==================================================

class DoseSchedule {
  final int? id; // null for a dose that isn't saved yet
  final String timeOfDay; // morning / noon / evening / night / custom
  final String doseTime; // "HH:MM" in 24-hour format, e.g. "20:00"

  const DoseSchedule({
    this.id,
    required this.timeOfDay,
    required this.doseTime,
  });

  /// Default clock times (same as the backend and the design).
  static const Map<String, String> defaultTimes = {
    'morning': '08:00',
    'noon': '14:00',
    'evening': '18:00',
    'night': '20:00',
  };

  factory DoseSchedule.fromJson(Map<String, dynamic> json) {
    return DoseSchedule(
      id: json['id'] as int?,
      timeOfDay: json['time_of_day'] as String,
      doseTime: json['dose_time'] as String,
    );
  }

  /// Creates a dose from "morning"/"noon"/... using the default time.
  factory DoseSchedule.fromTimeOfDay(String timeOfDay) {
    return DoseSchedule(
      timeOfDay: timeOfDay,
      doseTime: defaultTimes[timeOfDay] ?? '08:00',
    );
  }

  /// Picks the label for a clock time: before 12 → morning, before 17 → noon, ...
  static String timeOfDayForHour(int hour) {
    if (hour < 12) return 'morning';
    if (hour < 17) return 'noon';
    if (hour < 20) return 'evening';
    return 'night';
  }

  Map<String, dynamic> toJson() => {
    'time_of_day': timeOfDay,
    'dose_time': doseTime,
  };

  int get hour => int.parse(doseTime.split(':')[0]);
  int get minute => int.parse(doseTime.split(':')[1]);

  /// "Morning", "Noon", ...
  String get label => timeOfDay[0].toUpperCase() + timeOfDay.substring(1);

  /// "20:00" → "08:00 PM" (as shown in the design).
  String get displayTime {
    final period = hour >= 12 ? 'PM' : 'AM';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    return '${hour12.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
  }
}
