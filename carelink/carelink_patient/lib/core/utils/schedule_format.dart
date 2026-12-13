/// CareLink schedules are repeating weekdays (as stored in the database),
/// so the app shows a weekday and a time — never a calendar date.
library;

const carelinkWeekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// "09:00:00" -> "9:00 AM".
String clock12(String? value) {
  if (value == null || value.trim().isEmpty) return '';
  final parts = value.split(':');
  final hour = int.tryParse(parts.first) ?? 0;
  final minutes = parts.length > 1 ? parts[1].padLeft(2, '0') : '00';
  return '${hour % 12 == 0 ? 12 : hour % 12}:$minutes ${hour >= 12 ? 'PM' : 'AM'}';
}

/// Weekday name of a moment in Bangladesh time (UTC+06:00).
String bdWeekday(DateTime moment) =>
    carelinkWeekdays[moment.toUtc().add(const Duration(hours: 6)).weekday - 1];

/// "Saturday · 9:00 AM" for a moment in Bangladesh time.
String bdWeekdayTime(DateTime moment) {
  final local = moment.toUtc().add(const Duration(hours: 6));
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${bdWeekday(moment)} · ${clock12('$hh:$mm')}';
}
