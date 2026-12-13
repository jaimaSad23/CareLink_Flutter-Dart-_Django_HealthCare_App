// medicine_api_service.dart
// This is the ONLY file that talks to the Django server.
// The pages never call the internet directly, they ask this class.
//
// 3 functions = 3 APIs:
//   getCategories()   ->  GET /api/categories/
//   getMedicines()    ->  GET /api/medicines/?search=...&category=...
//   getMedicineById() ->  GET /api/medicines/5/

import 'dart:convert';

import '../../../core/network/api_config.dart';
import '../../../core/network/session_http.dart';
import '../domain/category_model.dart';
import '../domain/filter_options.dart';
import '../domain/medicine_model.dart';

class MedicineApiService {
  // ---------- 1) all categories ----------
  Future<List<CategoryModel>> getCategories() async {
    final response = await SessionHttp.shared
        .get(Uri.parse('${ApiConfig.baseUrl}/api/categories/'))
        .timeout(SessionHttp.readTimeout);

    if (response.statusCode != 200) {
      throw Exception('Could not load categories');
    }

    // utf8.decode keeps special letters correct. jsonDecode turns text into a Dart list.
    final List data = jsonDecode(utf8.decode(response.bodyBytes));
    return data.map((item) => CategoryModel.fromJson(item)).toList();
  }

  // ---------- 2) list of medicines (search + category filter) ----------
  // categoryId is optional. null means "All Medicines".
  Future<List<MedicineModel>> getMedicines({
    String search = '',
    int? categoryId,
    FilterOptions filter = const FilterOptions(),
  }) async {
    // Build the address. Example:  .../medicines/?search=para&category=1&sort=price_asc&in_stock=true
    String url =
        '${ApiConfig.baseUrl}/api/medicines/?search=${Uri.encodeComponent(search)}';
    if (categoryId != null) {
      url = '$url&category=$categoryId';
    }
    // The filter choices are added only if the user changed them
    if (filter.sort != 'default') {
      url = '$url&sort=${filter.sort}';
    }
    if (filter.inStockOnly) {
      url = '$url&in_stock=true';
    }
    if (filter.priceRange.start > 0) {
      url = '$url&min_price=${filter.priceRange.start.round()}';
    }
    if (filter.priceRange.end < maxFilterPrice) {
      url = '$url&max_price=${filter.priceRange.end.round()}';
    }

    final uri = Uri.parse(url);
    final params = Map<String, String>.of(uri.queryParameters);
    if (search.isEmpty) params.remove('search');
    final canonical = params.isEmpty
        ? Uri.parse('${ApiConfig.baseUrl}/api/medicines/')
        : uri.replace(queryParameters: params);
    final response = await SessionHttp.shared
        .get(canonical)
        .timeout(SessionHttp.readTimeout);

    if (response.statusCode != 200) {
      throw Exception('Could not load medicines');
    }

    final List data = jsonDecode(utf8.decode(response.bodyBytes));
    return data.map((item) => MedicineModel.fromJson(item)).toList();
  }

  // ---------- 3) one medicine with full details ----------
  Future<MedicineModel> getMedicineById(int id) async {
    final response = await SessionHttp.shared
        .get(Uri.parse('${ApiConfig.baseUrl}/api/medicines/$id/'))
        .timeout(SessionHttp.readTimeout);

    if (response.statusCode != 200) {
      throw Exception('Could not load medicine details');
    }

    final Map<String, dynamic> data = jsonDecode(
      utf8.decode(response.bodyBytes),
    );
    return MedicineModel.fromJson(data);
  }
}
