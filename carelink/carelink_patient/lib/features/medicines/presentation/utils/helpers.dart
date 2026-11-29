// helpers.dart
// Two small helper functions that are used in many places.

import 'package:flutter/material.dart';

// 1) Shows a small message at the bottom of the screen.
//    We use it for DUMMY buttons (Cart, Buy Now, Upload Prescription ...)
//    because those pages will be connected at the end of the project.
void showDummyMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
      .hideCurrentSnackBar(); // remove the old message first
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), duration: const Duration(seconds: 1)),
  );
}

// 2) Converts a number into a price text.   8 -> "৳ 8.00"
//    (If the Taka sign does not show on your device, change '৳' to 'Tk' here. Only one place!)
String formatPrice(double price) {
  return '৳ ${price.toStringAsFixed(2)}';
}
