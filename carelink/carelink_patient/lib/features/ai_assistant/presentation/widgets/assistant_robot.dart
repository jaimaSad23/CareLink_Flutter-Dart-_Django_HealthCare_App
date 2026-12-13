import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Friendly CareLink assistant illustration (a small waving robot inside a
/// glass bubble), drawn in code so no image asset is needed.
class AssistantRobot extends StatelessWidget {
  const AssistantRobot({super.key, this.size = 120});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size / 8),
      child: Image.asset(
        'assets/images/ai_robot.png',
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const CustomPaint(painter: _RobotPainter()),
      ),
    ),
  );
}

class _RobotPainter extends CustomPainter {
  const _RobotPainter();

  static const _green = Color(0xFF14B88A);
  static const _deep = Color(0xFF0A8B6D);
  static const _visor = Color(0xFF0E2A33);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s / 2);

    // Glass bubble.
    final bubble = Rect.fromCircle(center: center, radius: s * .48);
    canvas.drawCircle(
      center,
      s * .48,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.4),
          colors: [Color(0xF2FFFFFF), Color(0xB3E3F7EE), Color(0x80C5ECDC)],
          stops: [0, .7, 1],
        ).createShader(bubble),
    );
    canvas.drawCircle(
      center,
      s * .48,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .012
        ..color = Colors.white.withValues(alpha: .9),
    );
    // Sparkles.
    _sparkle(canvas, Offset(s * .2, s * .26), s * .05);
    _sparkle(canvas, Offset(s * .82, s * .3), s * .035);

    final white = Paint()..color = Colors.white;
    final shade = Paint()..color = const Color(0xFFE3ECEA);

    // Body.
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(s * .5, s * .8),
        width: s * .38,
        height: s * .26,
      ),
      Radius.circular(s * .1),
    );
    canvas.drawRRect(body.shift(Offset(0, s * .01)), shade);
    canvas.drawRRect(body, white);
    _heart(canvas, Offset(s * .5, s * .78), s * .07);

    // Waving arm.
    canvas.save();
    canvas.translate(s * .69, s * .72);
    canvas.rotate(-math.pi / 4);
    final arm = RRect.fromRectAndRadius(
      Rect.fromLTWH(-s * .04, -s * .2, s * .08, s * .2),
      Radius.circular(s * .04),
    );
    canvas.drawRRect(arm, white);
    canvas.drawCircle(Offset(0, -s * .21), s * .055, white);
    canvas.restore();

    // Antenna.
    final stem = Paint()
      ..color = Colors.white
      ..strokeWidth = s * .018
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(s * .5, s * .2), Offset(s * .5, s * .13), stem);
    canvas.drawCircle(Offset(s * .5, s * .12), s * .025, Paint()..color = _green);

    // Headphones.
    final phones = Paint()..color = _green;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(s * .22, s * .42),
          width: s * .09,
          height: s * .17,
        ),
        Radius.circular(s * .04),
      ),
      phones,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(s * .78, s * .42),
          width: s * .09,
          height: s * .17,
        ),
        Radius.circular(s * .04),
      ),
      phones,
    );

    // Head.
    final head = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(s * .5, s * .42),
        width: s * .54,
        height: s * .44,
      ),
      Radius.circular(s * .2),
    );
    canvas.drawRRect(head.shift(Offset(0, s * .012)), shade);
    canvas.drawRRect(head, white);

    // Visor with smiling eyes.
    final visorRect = Rect.fromCenter(
      center: Offset(s * .5, s * .43),
      width: s * .42,
      height: s * .27,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(visorRect, Radius.circular(s * .12)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF173B45), _visor],
        ).createShader(visorRect),
    );
    final eye = Paint()
      ..color = const Color(0xFF5CF2C2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * .026
      ..strokeCap = StrokeCap.round;
    for (final x in [s * .41, s * .59]) {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(x, s * .42), width: s * .08, height: s * .07),
        math.pi,
        math.pi,
        false,
        eye,
      );
    }
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(s * .5, s * .47),
        width: s * .1,
        height: s * .06,
      ),
      0,
      math.pi,
      false,
      eye..strokeWidth = s * .018,
    );
  }

  void _heart(Canvas canvas, Offset c, double r) {
    final path = Path()
      ..moveTo(c.dx, c.dy + r * .9)
      ..cubicTo(c.dx - r * 1.4, c.dy, c.dx - r * .8, c.dy - r, c.dx, c.dy - r * .35)
      ..cubicTo(c.dx + r * .8, c.dy - r, c.dx + r * 1.4, c.dy, c.dx, c.dy + r * .9)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .35
        ..color = _deep,
    );
  }

  void _sparkle(Canvas canvas, Offset c, double r) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
