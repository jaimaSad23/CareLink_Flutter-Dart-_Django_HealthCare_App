import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../cart/presentation/widgets/cart_icon.dart';

class DoctorDirectoryHeader extends StatelessWidget {
  const DoctorDirectoryHeader({super.key, required this.onUnavailableFeature});

  final ValueChanged<String> onUnavailableFeature;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 55,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Complete CareLink logo (includes text)
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Image.asset(
                'assets/images/carelink_logo.png',
                width: 155,
                height: 48,
                fit: BoxFit.contain,
                alignment: Alignment.centerLeft,
              ),
            ),
          ),

          const SizedBox(width: 5),

          // Cart
          const CartIcon(size: 23, width: 34),

          const SizedBox(width: 4),

          // Notifications
          _headerAction(Icons.notifications_none_rounded, 'Notifications'),

          const SizedBox(width: 7),

          // Profile
          InkWell(
            onTap: () => onUnavailableFeature('Profile'),
            borderRadius: BorderRadius.circular(24),
            child: const CircleAvatar(
              radius: 18,
              backgroundColor: Color(0xFFDCF5EB),
              child: Icon(Icons.person_outline_rounded, color: green, size: 22),
            ),
          ),

          const SizedBox(width: 2),

          // Dropdown
          const Icon(Icons.keyboard_arrow_down_rounded, color: navy, size: 20),
        ],
      ),
    );
  }

  Widget _headerAction(IconData icon, String title) {
    return SizedBox(
      width: 34,
      height: 40,
      child: IconButton(
        tooltip: title,
        onPressed: () => onUnavailableFeature(title),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        icon: Icon(icon, color: navy, size: 23),
      ),
    );
  }
}
