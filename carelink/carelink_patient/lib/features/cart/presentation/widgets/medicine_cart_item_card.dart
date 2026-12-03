import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../medicines/presentation/widgets/medicine_image.dart';
import '../../../medicines/presentation/widgets/quantity_selector.dart';
import '../../../medicines/presentation/utils/helpers.dart';
import '../../domain/medicine_cart_item.dart';
import 'medicine_cart_panel.dart';

class MedicineCartItemCard extends StatelessWidget {
  const MedicineCartItemCard({
    super.key,
    required this.item,
    required this.busy,
    required this.onQuantityChanged,
    required this.onRemove,
  });
  final MedicineCartItem item;
  final bool busy;
  final ValueChanged<int> onQuantityChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => MedicineCartPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: MedicineImage(imageUrl: item.imageUrl),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(item.genericName, style: const TextStyle(color: muted)),
                  Text(
                    item.dosageForm,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  Text(
                    '${formatPrice(item.unitPrice)} / item',
                    style: const TextStyle(
                      color: green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: busy ? null : onRemove,
              tooltip: 'Remove ${item.name}',
              icon: const Icon(Icons.delete_outline, color: muted),
            ),
          ],
        ),
        if (!item.inStock)
          const Text('Currently unavailable', style: TextStyle(color: danger)),
        if (item.requiresPrescription)
          const Text(
            'Prescription required · pharmacist approval needed',
            style: TextStyle(color: danger, fontSize: 12),
          ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            AbsorbPointer(
              absorbing: busy,
              child: QuantitySelector(
                quantity: item.quantity,
                onChanged: onQuantityChanged,
              ),
            ),
            Text(
              formatPrice(item.lineCents / 100),
              style: const TextStyle(
                color: green,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
