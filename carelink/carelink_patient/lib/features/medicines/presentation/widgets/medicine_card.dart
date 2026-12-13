// medicine_card.dart
// ONE medicine card of the grid on the Shopping page:
// picture, name, generic name, price and an "Add to Cart" button.
//
// The card does not know what happens on tap. The page gives it two functions:
//   onTap       -> open the details page
//   onAddToCart -> add one unit through the shopping page

import 'package:flutter/material.dart';

import '../../domain/medicine_model.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../utils/helpers.dart';
import 'medicine_image.dart';

class MedicineCard extends StatelessWidget {
  final MedicineModel medicine;
  final VoidCallback onTap;
  final VoidCallback? onAddToCart;
  final bool isAddingToCart;

  const MedicineCard({
    super.key,
    required this.medicine,
    required this.onTap,
    required this.onAddToCart,
    this.isAddingToCart = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      shadowColor: const Color(0x330A5C49),
      color: const Color(0xE5EAF9F1),
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE4F3ED)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          // 3 cards in a row, so the texts are small.
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Picture (takes all the free space) with a heart icon on the top-right corner
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: MedicineImage(
                        imageUrl: medicine.imageUrl,
                        label: medicine.name,
                        subtitle: medicine.genericName,
                      ),
                    ),
                    const Positioned(
                      top: 0,
                      right: 0,
                      child: Icon(Icons.favorite_border, size: 16, color: navy),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                medicine.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),
              Text(
                medicine.genericName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 2),
              Text(
                formatPrice(medicine.price),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: green,
                ),
              ),
              const SizedBox(height: 4),
              // Disable the action while a cart request is pending or stock is unavailable.
              InkWell(
                onTap: medicine.inStock && !isAddingToCart ? onAddToCart : null,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: double.infinity,
                  height: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: medicine.inStock ? green : muted),
                  ),
                  // scaleDown = the content only gets smaller if the button is too narrow (never bigger)
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        if (medicine.inStock)
                          const Icon(
                            Icons.shopping_cart_outlined,
                            size: 17,
                            color: green,
                          ),
                        const SizedBox(width: 3),
                        Text(
                          isAddingToCart
                              ? 'Adding...'
                              : medicine.inStock
                              ? 'Add to Cart'
                              : 'Out of Stock',
                          style: TextStyle(
                            fontSize: 13,
                            color: medicine.inStock ? green : muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
