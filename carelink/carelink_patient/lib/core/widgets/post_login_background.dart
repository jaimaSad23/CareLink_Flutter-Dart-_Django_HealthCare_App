import 'package:flutter/material.dart';

/// Signed-in background used by every CareLink page: a pale mint gradient with
/// soft light, flowing contour lines and leaves in the corners, matching the
/// CareLink design. Pages are wrapped automatically (see app_theme.dart), so a
/// nested [PostLoginBackground] only paints once.
class PostLoginBackground extends StatelessWidget {
  const PostLoginBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (_BackgroundScope.isPainted(context)) return child;
    return _BackgroundScope(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFF2FBF7),
              Color(0xFFE2F5EC),
              Color(0xFFD6F0E4),
              Color(0xFFE7F7F0),
            ],
            stops: [0, .35, .72, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _MintLeavesPainter()),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _BackgroundScope extends InheritedWidget {
  const _BackgroundScope({required super.child});

  static bool isPainted(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_BackgroundScope>() != null;

  @override
  bool updateShouldNotify(covariant InheritedWidget oldWidget) => false;
}

class _MintLeavesPainter extends CustomPainter {
  const _MintLeavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    void orb(Offset center, double radius, Color color) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }

    orb(
      Offset(size.width * .2, size.height * .05),
      size.width * .8,
      const Color(0xB3FFFFFF),
    );
    orb(
      Offset(size.width * .95, size.height * .5),
      size.width * .6,
      const Color(0x66F4FFFA),
    );
    orb(
      Offset(size.width * .05, size.height * .9),
      size.width * .55,
      const Color(0x40FFFFFF),
    );

    // Flowing light ribbons, as in the CareLink artwork.
    final ribbon = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: .55);
    for (var i = 0; i < 3; i++) {
      final dy = size.height * (.16 + i * .035);
      final path = Path()
        ..moveTo(size.width * .35, -10)
        ..cubicTo(
          size.width * .7,
          dy * .4,
          size.width * .85,
          dy,
          size.width + 20,
          dy + size.height * .05,
        );
      canvas.drawPath(path, ribbon);
    }
    for (var i = 0; i < 3; i++) {
      final y = size.height * (.78 + i * .03);
      final path = Path()
        ..moveTo(-20, y)
        ..cubicTo(
          size.width * .25,
          y - size.height * .06,
          size.width * .55,
          y + size.height * .05,
          size.width * .8,
          size.height + 10,
        );
      canvas.drawPath(path, ribbon);
    }

    // Leaves: a sprig in the top-left and a branch in the bottom-right.
    final double unit = size.shortestSide.clamp(280.0, 520.0).toDouble();
    _leaf(canvas, Offset(-unit * .03, unit * .36), unit * .24, .95, .55);
    _leaf(canvas, Offset(-unit * .01, unit * .37), unit * .17, .3, .45);

    final base = Offset(size.width + unit * .02, size.height - unit * .02);
    final stem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2E9E6A).withValues(alpha: .45);
    canvas.drawPath(
      Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(
          base.dx - unit * .18,
          base.dy - unit * .12,
          base.dx - unit * .26,
          base.dy - unit * .38,
        ),
      stem,
    );
    _leaf(canvas, base.translate(-unit * .05, -unit * .03), unit * .2, -1.2, .5);
    _leaf(canvas, base.translate(-unit * .13, -unit * .1), unit * .19, -.55, .55);
    _leaf(canvas, base.translate(-unit * .16, -unit * .17), unit * .17, -1.45, .5);
    _leaf(canvas, base.translate(-unit * .22, -unit * .26), unit * .15, -.35, .5);
    _leaf(canvas, base.translate(-unit * .25, -unit * .36), unit * .12, -1.0, .45);
  }

  void _leaf(
    Canvas canvas,
    Offset base,
    double length,
    double angle,
    double alpha,
  ) {
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(angle);
    final width = length * .36;
    final path = Path()
      ..moveTo(0, 0)
      ..cubicTo(width, -length * .18, width * .9, -length * .78, 0, -length)
      ..cubicTo(-width * .9, -length * .78, -width, -length * .18, 0, 0)
      ..close();
    final bounds = Rect.fromLTWH(-width, -length, width * 2, length);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            const Color(0xFF1E8F5C).withValues(alpha: alpha),
            const Color(0xFF6ED39F).withValues(alpha: alpha * .9),
          ],
        ).createShader(bounds),
    );
    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: alpha * .6);
    canvas.drawLine(Offset(0, -length * .03), Offset(0, -length * .93), vein);
    for (var i = 1; i <= 4; i++) {
      final y = -length * .17 * i;
      canvas.drawLine(Offset(0, y), Offset(width * .55, y - length * .1), vein);
      canvas.drawLine(Offset(0, y), Offset(-width * .55, y - length * .1), vein);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
