import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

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
          _headerAction(Icons.shopping_cart_outlined, 'Cart'),

          const SizedBox(width: 4),

          // Notifications
          Stack(
            clipBehavior: Clip.none,
            children: [
              _headerAction(Icons.notifications_none_rounded, 'Notifications'),
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF05D48),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),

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
