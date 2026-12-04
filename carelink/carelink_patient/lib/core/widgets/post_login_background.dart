import 'package:flutter/material.dart';

class PostLoginBackground extends StatelessWidget {
  const PostLoginBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFC1E7D9), Color(0xFFA4D5C2), Color(0xFFB5DFD0)],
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
    final line = Paint()
      ..color = const Color(0xFFEFFBF5).withValues(alpha: .32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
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
