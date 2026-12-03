import 'package:flutter/foundation.dart';

import '../../../core/network/medication_api_client.dart';
import '../../payments/domain/payment_details.dart';
import '../domain/medicine_cart_item.dart';
import '../domain/medicine_order_receipt.dart';

class MedicineCartService {
  static final ApiClient _api = ApiClient();
  static const _path = '/api/medicines/cart/';
  static final ValueNotifier<int> count = ValueNotifier<int>(0);

  static int _revision = 0;
  static void resetBadge() {
    _revision++;
    count.value = 0;
  }

  static List<MedicineCartItem> _read(dynamic data) {
    _revision++;
    final items = (data as List)
        .map((item) => MedicineCartItem.fromJson(item as Map<String, dynamic>))
        .toList();
    count.value = items.length;
    return items;
  }

  static Future<List<MedicineCartItem>> fetch() async =>
      _read(await _api.get(_path));
  static Future<void> refreshBadge() async {
    final revision = _revision;
    try {
      final data = await _api.get(_path);
      if (revision == _revision) count.value = (data as List).length;
    } catch (_) {
      /* The cart page offers retry. */
    }
  }

  static Future<List<MedicineCartItem>> add(
    int medicineId,
    int quantity,
  ) async => _read(
    await _api.postJson(_path, {
      'medicine_id': medicineId,
      'quantity': quantity,
    }),
  );
  static Future<List<MedicineCartItem>> update(int id, int quantity) async =>
      _read(await _api.patchJson('$_path$id/', {'quantity': quantity}));
  static Future<List<MedicineCartItem>> remove(int id) async =>
      _read(await _api.delete('$_path$id/'));

  static Future<MedicineOrderReceipt> checkout({
    required List<MedicineCartItem> items,
    required String address,
    required String note,
    required String promo,
    required PaymentSelection selection,
  }) async {
    final data = await _api.postJson('${_path}checkout/', {
      'items': items.map((item) => item.checkoutJson()).toList(),
      'delivery_address': address,
      'customer_note': note,
      'promo_code': promo,
      ...selection.toJson(),
    });
    final receipt = MedicineOrderReceipt.fromJson(data as Map<String, dynamic>);
    _revision++;
    count.value = data['cart_count'] as int;
    return receipt;
  }
}
