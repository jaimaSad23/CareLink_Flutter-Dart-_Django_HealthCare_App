import 'medicine_cart_item.dart';

class MedicineOrderReceipt {
  MedicineOrderReceipt.fromJson(Map<String, dynamic> json)
    : id = json['order_id'] as int,
      items = (json['items'] as List)
          .map(
            (item) => MedicineCartItem.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      address = json['delivery_address'] as String,
      total = double.parse(json['total'].toString()),
      paymentStatus = json['payment_status'] as String;

  final int id;
  final List<MedicineCartItem> items;
  final String address, paymentStatus;
  final double total;
}
