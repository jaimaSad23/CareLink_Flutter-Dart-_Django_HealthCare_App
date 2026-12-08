import '../../../core/network/medication_api_client.dart';

/// Administrator endpoints (see carelink_backend/config/admin_api.py).
class AdminApiService {
  AdminApiService({ApiClient? client}) : _api = client ?? ApiClient();
  final ApiClient _api;

  Future<Map<String, dynamic>> dashboard() async =>
      Map<String, dynamic>.from(await _api.get('/api/admin/dashboard/') as Map);

  /// Lists a resource: appointments, lab-bookings, medicine-orders, doctors,
  /// medicines or patients.
  Future<AdminPage> list(
    String resource, {
    String? status,
    String? query,
    Map<String, String> filters = const {},
    int limit = 50,
  }) async {
    final data = await _api.get(
      '/api/admin/$resource/',
      query: {
        'limit': '$limit',
        if (status != null && status.isNotEmpty) 'status': status,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        ...filters,
      },
    );
    final map = Map<String, dynamic>.from(data as Map);
    return AdminPage(
      rows: (map['results'] as List? ?? const [])
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(),
      count: map['count'] is int ? map['count'] as int : 0,
    );
  }

  Future<Map<String, dynamic>> update(
    String resource,
    int id,
    Map<String, dynamic> changes,
  ) async => Map<String, dynamic>.from(
    await _api.patchJson('/api/admin/$resource/$id/', changes) as Map,
  );
}

class AdminPage {
  const AdminPage({required this.rows, required this.count});
  final List<Map<String, dynamic>> rows;
  final int count;
}
