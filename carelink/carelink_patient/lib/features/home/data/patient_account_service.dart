import 'package:http/http.dart' as http;

import '../../../core/network/medication_api_client.dart';
import '../domain/patient_account.dart';

abstract final class PatientAccountService {
  static Future<PatientAccount> fetchAccount() async {
    final client = http.Client();
    try {
      final response = await ApiClient(httpClient: client)
          .get('/api/patient/me/');
      if (response is! Map<String, dynamic>) {
        throw ApiException('Invalid patient account response.');
      }
      return PatientAccount.fromJson(response);
    } finally {
      client.close();
    }
  }

  static Future<PatientAccount> updateHealth(
    Map<String, dynamic> values,
  ) async {
    final client = http.Client();
    try {
      final response = await ApiClient(httpClient: client)
          .patchJson('/api/patient/me/', values);
      if (response is! Map<String, dynamic>) {
        throw ApiException('Invalid patient account response.');
      }
      return PatientAccount.fromJson(response);
    } finally {
      client.close();
    }
  }
}
