import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/network/api_config.dart';
import '../../../core/network/session_http.dart';
import '../domain/appointment_receipt.dart';
import '../../payments/domain/payment_details.dart';

class BookingException implements Exception {
  const BookingException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Local-project booking: patient identity is selected on the Django server.
class AppointmentBookingService {
  static Future<AppointmentReceipt> book({
    required int slotId,
    String patientNote = '',
    required PaymentSelection payment,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/appointments/confirm/');
    final http.Response response;
    try {
      response = await SessionHttp.shared
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'slot': slotId,
              'patient_note': patientNote.trim(),
              ...payment.toJson(),
            }),
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const BookingException(
        'Cannot connect to Django. Check the backend.',
      );
    }

    dynamic data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {
      throw BookingException(
        'Unexpected server response (HTTP ${response.statusCode}).',
      );
    }

    if ((response.statusCode == 201 || response.statusCode == 200) &&
        data is Map) {
      return AppointmentReceipt.fromJson(Map<String, dynamic>.from(data));
    }

    String message =
        'Could not confirm appointment (HTTP ${response.statusCode}).';
    if (data is Map) {
      final detail = data['detail'] ?? data['slot'] ?? data['patient_note'];
      if (detail != null) message = detail.toString();
    }
    throw BookingException(message);
  }
}
