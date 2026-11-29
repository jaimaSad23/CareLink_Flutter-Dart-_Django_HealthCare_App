// category_icons.dart
// The database sends a short word for each category icon (example: "pain", "heart").
// This function turns that word into a real Flutter icon.

import 'package:flutter/material.dart';

IconData iconForCategory(String key) {
  switch (key) {
    case 'pain':
      return Icons.healing;
    case 'cough':
      return Icons.air;
    case 'gastric':
      return Icons.restaurant_outlined;
    case 'skin':
      return Icons.water_drop_outlined;
    case 'heart':
      return Icons.favorite_border;
    case 'vitamins':
      return Icons.local_pharmacy_outlined;
    case 'mind':
      return Icons.psychology_outlined;
    default:
      return Icons
          .medication_outlined; // if the word is unknown, show this icon
  }
}
