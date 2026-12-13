import 'dart:convert';

import '../../../core/network/api_config.dart';
import '../../../core/network/session_http.dart';
import '../domain/lab_models.dart';

class LabApiException implements Exception {
  const LabApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class LabApiService {
  static String get base => '${ApiConfig.baseUrl}/api/labs/';

  static Future<dynamic> _request(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$base$path');
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    final response =
        await (body == null
                ? SessionHttp.shared.get(uri, headers: headers)
                : SessionHttp.shared.post(
                    uri,
                    headers: headers,
                    body: jsonEncode(body),
                  ))
            .timeout(body == null ? SessionHttp.readTimeout : const Duration(seconds: 25));

    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const LabApiException(
        'Unable to read lab service response. Check Django.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LabApiException(
        decoded is Map
            ? (decoded['detail'] ?? decoded).toString()
            : decoded.toString(),
      );
    }
    return decoded;
  }

  static Future<LabCatalogue> catalogue() async {
    final json = await _request('catalogue/') as Map<String, dynamic>;
    return LabCatalogue(
      (json['tests'] as List)
          .map((item) => LabTest.fromJson(item as Map<String, dynamic>))
          .toList(),
      (json['centers'] as List)
          .map(
            (item) => DiagnosticCenter.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  static Future<List<LabOffering>> offerings(int id) async {
    final json = await _request('tests/$id/offerings/') as List;
    return json
        .map((item) => LabOffering.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  static Future<List<LabSlot>> slots(int id) async {
    final json = await _request('offerings/$id/slots/?weekly_only=1') as List;
    return json
        .map((item) => LabSlot.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  static Future<List<LabBooking>> bookings() async {
    final json = await _request('bookings/') as List;
    return json
        .map((item) => LabBooking.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  static Future<LabReport> report(int id) async {
    final json = await _request('bookings/$id/report/') as Map<String, dynamic>;
    return LabReport.fromJson(json);
  }

  static Future<Uri> reportDownload(int id) async {
    final data = await _request(
      'bookings/$id/report/ticket/',
      body: {},
    ) as Map<String, dynamic>;
    return Uri.parse('${base}bookings/$id/report/download/')
        .replace(queryParameters: {'ticket': data['ticket'] as String});
  }
}
