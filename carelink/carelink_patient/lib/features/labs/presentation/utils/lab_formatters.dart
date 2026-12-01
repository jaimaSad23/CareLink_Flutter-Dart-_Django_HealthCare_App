import 'package:flutter/material.dart';

import '../../domain/lab_models.dart';

String labMoney(double value) => '৳ ${value.toStringAsFixed(2)}';

String labDate(BuildContext context, DateTime utc) => MaterialLocalizations.of(context)
    .formatMediumDate(utc.toUtc().add(const Duration(hours: 6)));

String labTime(BuildContext context, DateTime utc) => MaterialLocalizations.of(context)
    .formatTimeOfDay(TimeOfDay.fromDateTime(utc.toUtc().add(const Duration(hours: 6))));

String labWhen(BuildContext context, DateTime utc) =>
    '${labDate(context, utc)} · ${labTime(context, utc)} (BD time)';

DateTime labSlotDate(LabSlot slot) => DateTime.utc(slot.dhaka.year, slot.dhaka.month, slot.dhaka.day);
