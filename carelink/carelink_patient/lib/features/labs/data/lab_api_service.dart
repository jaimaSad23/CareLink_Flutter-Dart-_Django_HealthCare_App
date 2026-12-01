import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/network/api_config.dart';
import '../../payments/domain/payment_details.dart';
import '../domain/lab_models.dart';

class LabApiException implements Exception {
  const LabApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class LabApiService {
  static String get base => '${ApiConfig.baseUrl}/api/labs/';

  static Future<dynamic> _request(String path, {Map<String, dynamic>? body}) async {
    final uri = Uri.parse('$base$path');
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    final response = await (body == null
        ? http.get(uri, headers: headers)
        : http.post(uri, headers: headers, body: jsonEncode(body)))
        .timeout(const Duration(seconds: 25));

    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const LabApiException('Unable to read lab service response. Check Django.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LabApiException(
        decoded is Map ? (decoded['detail'] ?? decoded).toString() : decoded.toString(),
      );
    }
    return decoded;
  }

  static Future<LabCatalogue> catalogue() async {
    final json = await _request('catalogue/') as Map<String, dynamic>;
    return LabCatalogue(
      (json['tests'] as List).map((item) => LabTest.fromJson(item as Map<String, dynamic>)).toList(),
      (json['centers'] as List).map((item) => DiagnosticCenter.fromJson(item as Map<String, dynamic>)).toList(),
    );
  }

  static Future<List<LabOffering>> offerings(int id) async {
    final json = await _request('tests/$id/offerings/') as List;
    return json.map((item) => LabOffering.fromJson(item as Map<String, dynamic>)).toList();
  }

  static Future<List<LabSlot>> slots(int id) async {
    final json = await _request('offerings/$id/slots/') as List;
    return json.map((item) => LabSlot.fromJson(item as Map<String, dynamic>)).toList();
  }

  // Retained for compatibility with the direct booking API.
  static Future<LabBooking> book({
    required int slotId,
    required String method,
    required String address,
    required PaymentSelection payment,
  }) async {
    final json = await _request('bookings/', body: {
      'slot_id': slotId,
      'collection_method': method,
      'address': address,
      ...payment.toJson(),
    }) as Map<String, dynamic>;
    return LabBooking.fromJson(json);
  }

  static Future<List<LabBooking>> bookings() async {
    final json = await _request('bookings/') as List;
    return json.map((item) => LabBooking.fromJson(item as Map<String, dynamic>)).toList();
  }

  static Future<LabReport> report(int id) async {
    final json = await _request('bookings/$id/report/') as Map<String, dynamic>;
    return LabReport.fromJson(json);
  }

  static Uri reportDownload(int id) => Uri.parse('${base}bookings/$id/report/download/');
}
