import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import 'medicine_cart_panel.dart';

class MedicineCartPromo extends StatelessWidget {
  const MedicineCartPromo({
    super.key,
    required this.code,
    required this.onChanged,
    required this.busy,
  });
  final String code;
  final ValueChanged<String> onChanged;
  final bool busy;

  @override
  Widget build(BuildContext context) => MedicineCartPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Promo code',
          style: TextStyle(color: navy, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final value in ['', 'CARELINK10', 'HEALTH50'])
              ChoiceChip(
                label: Text(value.isEmpty ? 'None' : value),
                selected: code == value,
                selectedColor: mint,
                onSelected: busy ? null : (_) => onChanged(value),
              ),
          ],
        ),
        const Text(
          'CARELINK10: 10% (rounded to whole taka). HEALTH50: ৳ 50 off on subtotals of ৳ 100 or more.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
      ],
    ),
  );
}
