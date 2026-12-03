// ==================================================
// MEDICINE API SERVICE
// PURPOSE: All page-1 calls to Django ("Your Medication").
//
//   fetchMedicines   GET    /api/medication/medicines/?search=
//   createMedicine   POST   /api/medication/medicines/
//   updateMedicine   PATCH  /api/medication/medicines/{id}/
//   deleteMedicine   DELETE /api/medication/medicines/{id}/
//   searchCatalogue  GET    /api/medication/catalogue/search/?q=
// ==================================================

import '../domain/catalogue_medicine.dart';
import '../domain/medicine.dart';
import '../../../core/network/medication_api_client.dart';

class MedicineApiService {
  final ApiClient _api;

  MedicineApiService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();

  /// Loads the patient's medicines.
  /// CALLS: GET /api/medication/medicines/?search=<text>
  /// RECEIVES: {"count": 3, "results": [medicine, ...]} → List<Medicine>
  Future<List<Medicine>> fetchMedicines({String search = ''}) async {
    final body = await _api.get(
      '/api/medication/medicines/',
      query: search.trim().isEmpty ? null : {'search': search.trim()},
    );
    return (body['results'] as List)
        .map((json) => Medicine.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Adds a medicine manually.
  /// CALLS: POST /api/medication/medicines/   SENDS: medicine fields + doses (+ catalogue choice)
  /// RECEIVES: the saved medicine (with its new id)
  Future<Medicine> createMedicine(Medicine medicine) async {
    final body = await _api.postJson(
      '/api/medication/medicines/',
      medicine.toCreateJson(),
    );
    return Medicine.fromJson(body as Map<String, dynamic>);
  }

  /// Changes some fields of a medicine (e.g. {"reminder_enabled": false} or new doses).
  /// CALLS: PATCH /api/medication/medicines/{id}/   SENDS: only the changed fields
  /// RECEIVES: the updated medicine
  Future<Medicine> updateMedicine(
    int medicineId,
    Map<String, dynamic> changes,
  ) async {
    final body = await _api.patchJson(
      '/api/medication/medicines/$medicineId/',
      changes,
    );
    return Medicine.fromJson(body as Map<String, dynamic>);
  }

  /// Removes a medicine.
  /// CALLS: DELETE /api/medication/medicines/{id}/   RECEIVES: nothing (204)
  Future<void> deleteMedicine(int medicineId) async {
    await _api.delete('/api/medication/medicines/$medicineId/');
  }

  /// Looks a medicine up in the Bangladesh medicine catalogue (spelling mistakes allowed).
  /// CALLS: GET /api/medication/catalogue/search/?q=<text>
  /// RECEIVES: {"results": [...]} → List<CatalogueMedicine>
  Future<List<CatalogueMedicine>> searchCatalogue(String query) async {
    final body = await _api.get(
      '/api/medication/catalogue/search/',
      query: {'q': query.trim()},
    );
    return (body['results'] as List)
        .map((json) => CatalogueMedicine.fromJson(json as Map<String, dynamic>))
        .toList();
  }
}
