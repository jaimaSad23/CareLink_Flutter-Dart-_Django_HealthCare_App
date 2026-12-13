import '../../../core/network/medication_api_client.dart';
import '../domain/patient_account.dart';

/// Uses the shared client: one kept-alive connection for the whole app
/// instead of a new connection (and TLS handshake) per request.
abstract final class PatientAccountService {
  static final _api = ApiClient();

  static Future<PatientAccount> fetchAccount() async {
    final response = await _api.get('/api/patient/me/');
    if (response is! Map<String, dynamic>) {
      throw ApiException('Invalid patient account response.');
    }
    return PatientAccount.fromJson(response);
  }

  static Future<PatientAccount> updateHealth(
    Map<String, dynamic> values,
  ) async {
    final response = await _api.patchJson('/api/patient/me/', values);
    if (response is! Map<String, dynamic>) {
      throw ApiException('Invalid patient account response.');
    }
    return PatientAccount.fromJson(response);
  }
}
