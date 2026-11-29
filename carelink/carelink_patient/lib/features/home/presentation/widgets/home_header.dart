import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

/// The header and patient profile are display-only in the current demo.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    this.cartItemCount = 0,
    this.unreadNotificationCount = 0,
  });

  final int cartItemCount;
  final int unreadNotificationCount;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: Image.asset(
            'assets/images/carelink_logo.png',
            width: 165,
            height: 48,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Text(
              'CareLink',
              style: TextStyle(
                fontSize: 25,
                color: navy,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      _HeaderIcon(
        icon: Icons.shopping_cart_outlined,
        showBadge: cartItemCount > 0,
      ),
      const SizedBox(width: 10),
      _HeaderIcon(
        icon: Icons.notifications_none_rounded,
        showBadge: unreadNotificationCount > 0,
      ),
      const SizedBox(width: 10),
      const CircleAvatar(
        radius: 17,
        backgroundColor: mint,
        child: Icon(Icons.person_rounded, color: green, size: 22),
      ),
      const Icon(Icons.keyboard_arrow_down_rounded, color: muted, size: 18),
    ],
  );
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({required this.icon, required this.showBadge});
  final IconData icon;
  final bool showBadge;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Icon(icon, color: navy, size: 26),
      if (showBadge)
        Positioned(
          right: 0,
          top: 0,
          child: Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: danger,
              shape: BoxShape.circle,
            ),
          ),
        ),
    ],
  );
}

class HomeGreeting extends StatelessWidget {
  const HomeGreeting({super.key});

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good Morning,'
        : hour < 17
        ? 'Good Afternoon,'
        : 'Good Evening,';
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 300;
        final message = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              greeting,
              style: const TextStyle(
                color: muted,
                fontSize: 17,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'Ayesha Rahman',
              style: TextStyle(
                color: navy,
                fontSize: 23,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Your health matters. We’re here to support you every step of the way.',
              style: TextStyle(color: muted, fontSize: 12, height: 1.4),
            ),
          ],
        );
        final illustration = ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.asset(
            'assets/images/home_health_hero.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: mint,
              child: Center(
                child: Icon(Icons.favorite_rounded, size: 50, color: green),
              ),
            ),
          ),
        );
        if (compact)
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              message,
              const SizedBox(height: 10),
              SizedBox(height: 110, child: illustration),
            ],
          );
        return Row(
          children: [
            Expanded(flex: 6, child: message),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: AspectRatio(aspectRatio: 1.15, child: illustration),
            ),
          ],
        );
      },
    );
  }
}
