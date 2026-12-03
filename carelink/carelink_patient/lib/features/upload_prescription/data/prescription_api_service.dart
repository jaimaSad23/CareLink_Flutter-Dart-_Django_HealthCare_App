// ==================================================
// PRESCRIPTION API SERVICE
// PURPOSE: All page-2 calls to Django ("Upload Prescription").
//
//   analyzePrescription  POST   /api/medication/prescriptions/analyze/       (image upload)
//   confirmMedicines     POST   /api/medication/prescriptions/{id}/confirm/
//   deletePrescription   DELETE /api/medication/prescriptions/{id}/
// ==================================================

import 'dart:io';

import '../../my_medication/domain/medicine.dart';
import '../domain/prescription_analysis.dart';
import '../../../core/network/medication_api_client.dart';

class PrescriptionApiService {
  final ApiClient _api;

  PrescriptionApiService({ApiClient? apiClient})
    : _api = apiClient ?? ApiClient();

  /// Sends the prescription photo for AI analysis.
  /// CALLS: POST /api/medication/prescriptions/analyze/  (multipart field "image")
  /// RECEIVES: extracted medicines + verification + vitals → PrescriptionAnalysis
  /// NOTE: nothing is saved as a medicine yet; this is a draft for review.
  Future<PrescriptionAnalysis> analyzePrescription(File image) async {
    final body = await _api.postFile(
      '/api/medication/prescriptions/analyze/',
      'image',
      image,
      timeout: const Duration(seconds: 90),
    );
    return PrescriptionAnalysis.fromJson(body as Map<String, dynamic>);
  }

  /// Saves the medicines the patient reviewed and ticked.
  /// CALLS: POST /api/medication/prescriptions/{id}/confirm/
  /// SENDS: {"medicines": [ReviewedMedicine.toConfirmJson(), ...]}
  /// RECEIVES: {"saved_medicines": [...]} → List<Medicine>
  Future<List<Medicine>> confirmMedicines(
    int prescriptionId,
    List<ReviewedMedicine> medicines,
  ) async {
    final body = await _api.postJson(
      '/api/medication/prescriptions/$prescriptionId/confirm/',
      {
        'medicines': medicines
            .map((medicine) => medicine.toConfirmJson())
            .toList(),
      },
    );
    return (body['saved_medicines'] as List)
        .map((json) => Medicine.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Deletes the uploaded image and its analysis from the server.
  /// CALLS: DELETE /api/medication/prescriptions/{id}/
  Future<void> deletePrescription(int prescriptionId) async {
    await _api.delete('/api/medication/prescriptions/$prescriptionId/');
  }
}
