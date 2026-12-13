import 'package:flutter/material.dart';

/// Shimmering placeholder cards shown while a page loads, so the layout
/// appears at once instead of an empty screen with a spinner.
class CareLinkSkeleton extends StatefulWidget {
  const CareLinkSkeleton({super.key, this.cards = 4, this.cardHeight = 92});

  final int cards;
  final double cardHeight;

  @override
  State<CareLinkSkeleton> createState() => _CareLinkSkeletonState();
}

class _CareLinkSkeletonState extends State<CareLinkSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  Widget _bar(double width, double height) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFDDEFE7),
      borderRadius: BorderRadius.circular(8),
    ),
  );

  Widget _card() => Container(
    height: widget.cardHeight,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white),
    ),
    child: Row(
      children: [
        Container(
          width: widget.cardHeight - 28,
          decoration: BoxDecoration(
            color: const Color(0xFFDDEFE7),
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _bar(c.maxWidth * .75, 13),
                const SizedBox(height: 10),
                _bar(c.maxWidth * .5, 10),
                const SizedBox(height: 8),
                _bar(c.maxWidth * .35, 10),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: AnimatedBuilder(
        animation: _shimmer,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) {
            final t = _shimmer.value * 2 - .5;
            return LinearGradient(
              begin: Alignment(-1 + t * 2, -.3),
              end: Alignment(t * 2, .3),
              colors: const [
                Color(0x00FFFFFF),
                Color(0x99FFFFFF),
                Color(0x00FFFFFF),
              ],
            ).createShader(rect);
          },
          child: child,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [for (var i = 0; i < widget.cards; i++) _card()],
        ),
      ),
    ),
  );
}
