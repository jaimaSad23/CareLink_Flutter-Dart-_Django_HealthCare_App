// medicine_api_service.dart
// This is the ONLY file that talks to the Django server.
// The pages never call the internet directly, they ask this class.
//
// 3 functions = 3 APIs:
//   getCategories()   ->  GET /api/categories/
//   getMedicines()    ->  GET /api/medicines/?search=...&category=...
//   getMedicineById() ->  GET /api/medicines/5/

import '../../../core/network/medication_api_client.dart';
import '../domain/category_model.dart';
import '../domain/filter_options.dart';
import '../domain/medicine_model.dart';

class MedicineApiService {
  static final _api = ApiClient();
  // ---------- 1) all categories ----------
  Future<List<CategoryModel>> getCategories() async {
    final data = await _api.get('/api/categories/') as List;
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
    final query = <String, String>{};
    if (search.isNotEmpty) query['search'] = search;
    if (categoryId != null) {
      query['category'] = '$categoryId';
    }
    // The filter choices are added only if the user changed them
    if (filter.sort != 'default') {
      query['sort'] = filter.sort;
    }
    if (filter.inStockOnly) {
      query['in_stock'] = 'true';
    }
    if (filter.priceRange.start > 0) {
      query['min_price'] = '${filter.priceRange.start.round()}';
    }
    if (filter.priceRange.end < maxFilterPrice) {
      query['max_price'] = '${filter.priceRange.end.round()}';
    }

    final data = await _api.get('/api/medicines/',
        query: query.isEmpty ? null : query) as List;
    return data.map((item) => MedicineModel.fromJson(item)).toList();
  }

  // ---------- 3) one medicine with full details ----------
  Future<MedicineModel> getMedicineById(int id) async {
    final data = await _api.get('/api/medicines/$id/') as Map<String, dynamic>;
    return MedicineModel.fromJson(data);
  }
}
