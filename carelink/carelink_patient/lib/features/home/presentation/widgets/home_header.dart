import 'dart:async';
import '../../../../core/utils/local_greeting.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

class HomeGreeting extends StatefulWidget {
  const HomeGreeting({super.key, required this.displayName});

  final String displayName;

  @override
  State<HomeGreeting> createState() => _HomeGreetingState();
}

class _HomeGreetingState extends State<HomeGreeting> with WidgetsBindingObserver {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }
  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final greeting = localGreeting();
    final icon = greeting == 'Good morning'
        ? Icons.wb_sunny_rounded
        : greeting == 'Good afternoon'
        ? Icons.wb_cloudy_rounded
        : Icons.nightlight_round;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 270;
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
              widget.displayName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -.3,
              ),
            ),
            const SizedBox(height: 9),
            Container(width: 48, height: 3, decoration: BoxDecoration(color: const Color(0xFF9FE8CE), borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 9),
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
        final body = compact
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                message, const SizedBox(height: 12),
                ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.asset(
                  'assets/images/home_health_hero.jpg', height: 120, fit: BoxFit.contain, errorBuilder: (_, _, _) => const Icon(Icons.favorite_outline, color: Colors.white))),
              ])
            : Stack(children: [
                Positioned.fill(child: Align(alignment: Alignment.centerRight,
                  child: FractionallySizedBox(widthFactor: .55, heightFactor: 1,
                    child: ShaderMask(
                      shaderCallback: (rect) => const LinearGradient(
                        colors: [Colors.transparent, Colors.white, Colors.white],
                        stops: [0, .42, 1],
                      ).createShader(rect),
                      blendMode: BlendMode.dstIn,
                      child: Image.asset('assets/images/home_health_hero.jpg', fit: BoxFit.contain, alignment: Alignment.centerRight, errorBuilder: (_, _, _) => const Icon(Icons.favorite_outline, color: Colors.white)),
                    ),
                  ),
                )),
                Row(children: [Expanded(flex: 57, child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 6, 0, 6), child: message)),
                  const Spacer(flex: 43)]),
              ]);
        return Container(
          padding: const EdgeInsets.all(18),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: heroGradient,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0x96FFFFFF), width: 1.5),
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
