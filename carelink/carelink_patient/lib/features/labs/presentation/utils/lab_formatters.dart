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

/// Display recurring Bangladesh time, with no calendar date.
String labScheduleTime(String startTime) {
  final parts = startTime.split(':');
  final h = int.parse(parts[0]);
  final m = int.parse(parts[1]);
  return '${h % 12 == 0 ? 12 : h % 12}:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
}

/// Only for an occurrence already resolved by the server at confirmation.
String labConfirmedWhen(BuildContext context, DateTime utc) =>
    '${labWhen(context, utc)} · ${labDate(context, utc)}';
