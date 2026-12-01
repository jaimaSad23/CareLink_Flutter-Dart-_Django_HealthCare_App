import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../utils/lab_category_icons.dart';

class LabCategoryFilter extends StatelessWidget {
  const LabCategoryFilter({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.onSelected,
  });

  final List<String> categories;
  final String selectedCategory;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in categories)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: ChoiceChip(
                label: Text(category),
                selected: selectedCategory == category,
                onSelected: (_) => onSelected(category),
                selectedColor: mint,
                avatar: Icon(
                  labIcon(category),
                  color: green,
                  size: 18,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
