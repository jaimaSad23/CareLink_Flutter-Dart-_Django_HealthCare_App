import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/network/api_config.dart';
import '../../../core/network/session_http.dart';
import '../domain/doctor_slot.dart';

/// Reads available recurring weekly consultation slots from Django.
class DoctorSlotService {
  static const List<String> weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static Future<List<DoctorSlot>> getAvailableSlots(int doctorId) async {
    final uri = Uri.parse('${ApiConfig.doctorsUrl}$doctorId/slots/');
    final http.Response response;
    try {
      response = await SessionHttp.shared
          .get(uri)
          .timeout(const Duration(seconds: 20));
    } catch (error) {
      throw Exception('Cannot connect to the doctor schedule: $error');
    }
    if (response.statusCode != 200) {
      throw Exception(
        'Could not load available times (HTTP ${response.statusCode}).',
      );
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw Exception('The server returned an invalid schedule response.');
    }
    if (decoded is! List) {
      throw Exception('Expected a list of doctor slots from Django.');
    }
    final slots = decoded
        .map(
          (item) => DoctorSlot.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .where(
          (slot) =>
              weekdays.contains(slot.dayOfWeek) &&
              (slot.consultationType == 'video' ||
                  slot.consultationType == 'physical'),
        )
        .toList();
    slots.sort((a, b) {
      final dayOrder = weekdays
          .indexOf(a.dayOfWeek)
          .compareTo(weekdays.indexOf(b.dayOfWeek));
      if (dayOrder != 0) return dayOrder;
      final timeOrder = a.startTime.compareTo(b.startTime);
      return timeOrder != 0
          ? timeOrder
          : a.consultationType.compareTo(b.consultationType);
    });
    return slots;
  }
}
