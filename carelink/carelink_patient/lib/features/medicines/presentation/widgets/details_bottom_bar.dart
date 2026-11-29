// details_bottom_bar.dart
// The fixed bar at the bottom of the Details page:
// total price on the left, [Add to Cart] and [Buy Now] buttons on the right.
// Both buttons are DUMMY for now (the page decides what they do).

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../utils/helpers.dart';

class DetailsBottomBar extends StatelessWidget {
  final double totalPrice;
  final String medicineName;
  final int quantity;
  final bool inStock;
  final VoidCallback onAddToCart;
  final VoidCallback onBuyNow;

  const DetailsBottomBar({
    super.key,
    required this.totalPrice,
    required this.medicineName,
    required this.quantity,
    required this.inStock,
    required this.onAddToCart,
    required this.onBuyNow,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Color(0x1A13897A),
            blurRadius: 10,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            // Total price + name
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown, // shrink the text if there is not enough space
                    child: Text(
                      formatPrice(totalPrice),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: green,
                      ),
                    ),
                  ),
                  Text(
                    quantity > 1 ? '$medicineName x $quantity' : medicineName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 1,
              height: 36,
              color: cardBorder,
            ), // thin line between price and buttons
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: inStock ? onAddToCart : null,
              icon: const Icon(Icons.shopping_cart_outlined, size: 18),
              label: const Text('Add to Cart', style: TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: green,
                side: const BorderSide(color: green),
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: inStock ? onBuyNow : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Buy Now', style: TextStyle(fontSize: 13)),
                  SizedBox(width: 6),
                  Icon(Icons.arrow_forward, size: 18),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
