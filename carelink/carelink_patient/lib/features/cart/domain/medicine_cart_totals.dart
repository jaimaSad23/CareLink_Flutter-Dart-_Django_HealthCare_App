import 'medicine_cart_item.dart';

/// Demo delivery and promotion rules adapted from the standalone cart.
/// The backend independently checks every amount at checkout.
class MedicineCartTotals {
  MedicineCartTotals(List<MedicineCartItem> items, String promoCode)
    : subtotalCents = items.fold<int>(0, (sum, item) => sum + item.lineCents),
      isEmpty = items.isEmpty, promo = promoCode;

  final int subtotalCents;
  final bool isEmpty;
  final String promo;
  int get deliveryCents => isEmpty || subtotalCents >= 50000 ? 0 : 5000;
  int get discountCents {
    if (promo == 'CARELINK10') return ((subtotalCents + 500) ~/ 1000) * 100;
    if (promo == 'HEALTH50' && subtotalCents >= 10000) return 5000;
    return 0;
  }
  double get subtotal => subtotalCents / 100;
  double get delivery => deliveryCents / 100;
  double get discount => discountCents / 100;
  double get total => (subtotalCents + deliveryCents - discountCents) / 100;
}
