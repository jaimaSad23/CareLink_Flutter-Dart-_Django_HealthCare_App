import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/api_config.dart';
import '../../../core/network/session_http.dart';
import '../../payments/domain/payment_details.dart';
import '../domain/lab_cart_item.dart';
import '../domain/lab_checkout_receipt.dart';

class LabCartService {
  static final ValueNotifier<int> count = ValueNotifier<int>(0);
  static int _revision = 0;
  static void resetBadge() {
    _revision++;
    count.value = 0;
  }

  static String get base => '${ApiConfig.baseUrl}/api/labs/cart/';

  static Future<dynamic> _request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final request = http.Request(method, Uri.parse('$base$path'));
    request.headers.addAll({
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    });
    if (body != null) request.body = jsonEncode(body);
    final client = SessionHttp();
    try {
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));
      dynamic decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        throw Exception('Unable to read the cart response. Check Django.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          decoded is Map
              ? (decoded['detail'] ?? decoded).toString()
              : decoded.toString(),
        );
      }
      return decoded;
    } finally {
      client.close();
    }
  }

  static List<LabCartItem> _items(dynamic data) {
    final items = (data as List)
        .map((v) => LabCartItem.fromJson(v as Map<String, dynamic>))
        .toList();
    _revision++;
    count.value = items.length;
    return items;
  }

  static Future<List<LabCartItem>> fetch() async => _items(await _request(''));
  static Future<void> refreshBadge() async {
    final revision = _revision;
    try {
      final data = await _request('');
      if (revision == _revision) count.value = (data as List).length;
    } catch (_) {
      /* Cart page shows errors and retry. */
    }
  }

  static Future<List<LabCartItem>> add({
    required int weeklySlotId,
    required DateTime expectedStartsAt,
    required String method,
    required String address,
  }) async => _items(
    await _request(
      '',
      method: 'POST',
      body: {
        'weekly_slot_id': weeklySlotId,
        'expected_starts_at': expectedStartsAt.toUtc().toIso8601String(),
        'collection_method': method,
        'address': address,
      },
    ),
  );
  static Future<List<LabCartItem>> remove(int id) async =>
      _items(await _request('$id/', method: 'DELETE'));
  static Future<LabCheckoutReceipt> checkout(
    List<int> ids,
    PaymentSelection selection,
  ) async {
    final data = await _request(
      'checkout/',
      method: 'POST',
      body: {'item_ids': ids, ...selection.toJson()},
    );
    final receipt = LabCheckoutReceipt.fromJson(data as Map<String, dynamic>);
    _revision++;
    count.value = data['cart_count'] as int;
    return receipt;
  }
}
