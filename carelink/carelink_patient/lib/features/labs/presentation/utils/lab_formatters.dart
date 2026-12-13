import 'package:flutter/material.dart';

String labMoney(double value) => '৳ ${value.toStringAsFixed(2)}';

String labDate(BuildContext context, DateTime utc) =>
    MaterialLocalizations.of(context)
        .formatMediumDate(utc.toUtc().add(const Duration(hours: 6)));

String labTime(BuildContext context, DateTime utc) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(utc.toUtc().add(const Duration(hours: 6))),
    );

/// Lab schedules repeat weekly, so they are shown as weekday and time
/// (Bangladesh time), never as a calendar date.
String labWhen(BuildContext context, DateTime utc) =>
    '${labWeekday(utc.toUtc().add(const Duration(hours: 6)).weekday)} · ${labTime(context, utc)} (BD time)';

String labWeekday(int day) => const [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
][day - 1];

/// Display recurring schedule times consistently in 12-hour Bangladesh time.
String labScheduleTime(DateTime utc) {
  final local = utc.toUtc().add(const Duration(hours: 6));
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute == 0
      ? ''
      : ':${local.minute.toString().padLeft(2, '0')}';
  return '$hour$minute ${local.hour < 12 ? 'AM' : 'PM'}';
}
