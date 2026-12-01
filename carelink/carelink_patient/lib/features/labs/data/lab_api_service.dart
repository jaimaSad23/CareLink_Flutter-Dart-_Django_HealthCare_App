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
  static Future<dynamic> _request(String path, {Map<String,dynamic>? body}) async {
    final uri = Uri.parse('$base$path');
    final headers = {'Accept':'application/json','Content-Type':'application/json'};
    final response = await (body == null ? http.get(uri, headers: headers) :
      http.post(uri, headers: headers, body: jsonEncode(body))).timeout(const Duration(seconds: 25));
    dynamic decoded;
    try { decoded = jsonDecode(utf8.decode(response.bodyBytes)); } catch (_) {
      throw const LabApiException('Unable to read lab service response. Check Django.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LabApiException(decoded is Map ? (decoded['detail'] ?? decoded).toString() : decoded.toString());
    }
    return decoded;
  }

  static Future<LabCatalogue> catalogue() async {
    final j = await _request('catalogue/') as Map<String,dynamic>;
    return LabCatalogue((j['tests'] as List).map((x) => LabTest.fromJson(x as Map<String,dynamic>)).toList(),
      (j['centers'] as List).map((x) => DiagnosticCenter.fromJson(x as Map<String,dynamic>)).toList());
  }
  static Future<List<LabOffering>> offerings(int id) async =>
    (await _request('tests/$id/offerings/') as List).map((x) => LabOffering.fromJson(x as Map<String,dynamic>)).toList();
  static Future<List<LabSlot>> slots(int id) async =>
    (await _request('offerings/$id/slots/') as List).map((x) => LabSlot.fromJson(x as Map<String,dynamic>)).toList();
  static Future<LabBooking> book({required int slotId, required String method,
    required String address, required PaymentSelection payment}) async => LabBooking.fromJson(
      await _request('bookings/',body: {'slot_id':slotId,'collection_method':method,'address':address,...payment.toJson()}) as Map<String,dynamic>);
  static Future<List<LabBooking>> bookings() async =>
    (await _request('bookings/') as List).map((x) => LabBooking.fromJson(x as Map<String,dynamic>)).toList();
  static Future<LabReport> report(int id) async => LabReport.fromJson(await _request('bookings/$id/report/') as Map<String,dynamic>);
  static Uri reportDownload(int id) => Uri.parse('${base}bookings/$id/report/download/');
}
