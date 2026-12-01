// shopping_header.dart
// The top bar of the Shopping page: logo + cart + notification + profile picture.
// Cart opens the shared cart; notifications remain a placeholder.

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../utils/helpers.dart';
import '../../../cart/presentation/widgets/cart_icon.dart';

class ShoppingHeader extends StatelessWidget {
  const ShoppingHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: Row(
        children: [
          // The real CareLink logo (icon + name) from the assets/images folder
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Image.asset(
                'assets/images/carelink_logo.png',
                height: 34,
                fit: BoxFit.contain,
              ),
            ),
          ),
          // Badge = the small red dot on the icon
          const CartIcon(),
          IconButton(
            icon: const Icon(Icons.notifications_none, color: navy),
            onPressed: () => showDummyMessage(
              context,
              'Notifications will be connected later',
            ),
          ),
          const CircleAvatar(
            radius: 18,
            backgroundColor: mint,
            child: Icon(Icons.person, size: 22, color: green),
          ),
          const Icon(Icons.keyboard_arrow_down, color: muted),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}
