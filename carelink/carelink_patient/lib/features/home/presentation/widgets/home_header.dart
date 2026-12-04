import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class HomeGreeting extends StatelessWidget {
  const HomeGreeting({super.key, required this.displayName});

  final String displayName;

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
            Text(
              displayName,
              style: const TextStyle(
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
            errorBuilder: (_, _, _) => const ColoredBox(
              color: mint,
              child: Center(
                child: Icon(Icons.favorite_rounded, size: 50, color: green),
              ),
            ),
          ),
        );
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              message,
              const SizedBox(height: 10),
              SizedBox(height: 110, child: illustration),
            ],
          );
        }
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
