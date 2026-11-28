import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';

/// Extracted from the original directory screen; owns only its UI.
class DoctorDirectoryHeader extends StatelessWidget {
  const DoctorDirectoryHeader({super.key, required this.onUnavailableFeature});
  final ValueChanged<String> onUnavailableFeature;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 45,
          height: 45,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: -0.65,
                child: const Icon(
                  Icons.favorite_border_rounded,
                  color: Color(0xFF02B993),
                  size: 37,
                ),
              ),
              Transform.translate(
                offset: const Offset(7, 7),
                child: Transform.rotate(
                  angle: 0.65,
                  child: const Icon(
                    Icons.favorite_border_rounded,
                    color: navy,
                    size: 30,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 5),
        const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Care',
                style: TextStyle(color: navy),
              ),
              TextSpan(
                text: 'Link',
                style: TextStyle(color: green),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.3,
          ),
        ),
        const Spacer(),
        _headerAction(Icons.shopping_cart_outlined, 'Cart'),
        const SizedBox(width: 7),
        Stack(
          children: [
            _headerAction(Icons.notifications_none_rounded, 'Notifications'),
            Positioned(
              top: 7,
              right: 9,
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
        const SizedBox(width: 5),
        InkWell(
          onTap: () => onUnavailableFeature('Profile'),
          borderRadius: BorderRadius.circular(30),
          child: const CircleAvatar(
            radius: 19,
            backgroundColor: Color(0xFFDCF5EB),
            child: Icon(Icons.person_outline_rounded, color: green),
          ),
        ),
        const Icon(Icons.keyboard_arrow_down_rounded, color: navy, size: 22),
      ],
    );
  }
  Widget _headerAction(IconData icon, String title) {
    return IconButton(
      tooltip: title,
      onPressed: () => onUnavailableFeature(title),
      icon: Icon(icon, color: navy, size: 26),
    );
  }
}
