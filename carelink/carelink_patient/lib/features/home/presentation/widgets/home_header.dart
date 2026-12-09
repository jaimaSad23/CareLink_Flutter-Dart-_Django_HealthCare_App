import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

class HomeGreeting extends StatelessWidget {
  const HomeGreeting({super.key, required this.displayName});

  final String displayName;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    final icon = hour < 12
        ? Icons.wb_sunny_rounded
        : hour < 17
        ? Icons.wb_cloudy_rounded
        : Icons.nightlight_round;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 300;
        final message = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: const Color(0xFFFFD98A), size: 18),
                const SizedBox(width: 6),
                Text(
                  greeting,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .85),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              displayName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your health matters. We’re here to support you every step of the way.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: .78),
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ],
        );
        final illustration = Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withValues(alpha: .5),
              width: 2,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'assets/images/home_health_hero.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => ColoredBox(
                color: Colors.white.withValues(alpha: .12),
                child: const Center(
                  child: Icon(
                    Icons.favorite_rounded,
                    size: 46,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        );
        final body = compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  message,
                  const SizedBox(height: 12),
                  SizedBox(height: 110, child: illustration),
                ],
              )
            : Row(
                children: [
                  Expanded(flex: 6, child: message),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 4,
                    child: AspectRatio(aspectRatio: 1.1, child: illustration),
                  ),
                ],
              );
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: heroGradient,
            borderRadius: BorderRadius.circular(26),
            boxShadow: elevatedShadow(1.3),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                right: -40,
                top: -50,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: .06),
                  ),
                ),
              ),
              body,
            ],
          ),
        );
      },
    );
  }
}
