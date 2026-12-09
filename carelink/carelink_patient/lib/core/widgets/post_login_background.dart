import 'package:flutter/material.dart';

/// Signed-in background: the CareLink mint gradient with soft light orbs and
/// fine contour lines, so glass cards on top read with depth.
class PostLoginBackground extends StatelessWidget {
  const PostLoginBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFD3F0E5),
          Color(0xFFB4DFCF),
          Color(0xFFA6D6C4),
          Color(0xFFBEE5D7),
        ],
        stops: [0, .38, .7, 1],
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: _MintPattern())),
        ),
        child,
      ],
    ),
  );
}

class _MintPattern extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    void orb(Offset center, double radius, Color color) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(rect),
      );
    }

    orb(
      Offset(size.width * .15, size.height * .08),
      size.width * .75,
      const Color(0x8CFFFFFF),
    );
    orb(
      Offset(size.width * .95, size.height * .45),
      size.width * .6,
      const Color(0x40E9FFF6),
    );
    orb(
      Offset(size.width * .1, size.height * .95),
      size.width * .55,
      const Color(0x33FFF4D6),
    );

    final line = Paint()
      ..color = const Color(0xFFF3FCF8).withValues(alpha: .30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final center = Offset(size.width * 1.16, size.height * .22);
    for (var i = 0; i < 8; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: 180 + i * 47.0,
          height: 320 + i * 63.0,
        ),
        line,
      );
    }
    final lower = Offset(-size.width * .18, size.height * .83);
    for (var i = 0; i < 6; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: lower,
          width: 140 + i * 48.0,
          height: 220 + i * 58.0,
        ),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
