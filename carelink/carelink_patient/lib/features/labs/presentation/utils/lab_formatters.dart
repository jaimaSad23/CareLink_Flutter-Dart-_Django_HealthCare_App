import 'package:flutter/material.dart';

String labMoney(double value) => '৳ ${value.toStringAsFixed(2)}';

String labDate(BuildContext context, DateTime utc) =>
    MaterialLocalizations.of(context)
        .formatMediumDate(utc.toUtc().add(const Duration(hours: 6)));

String labTime(BuildContext context, DateTime utc) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(utc.toUtc().add(const Duration(hours: 6))),
    );

String labWhen(BuildContext context, DateTime utc) =>
    '${labDate(context, utc)} · ${labTime(context, utc)} (BD time)';

String labWeekday(int day) => const [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
][day - 1];
