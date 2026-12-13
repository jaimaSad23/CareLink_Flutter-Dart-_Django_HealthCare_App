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
          color: Color(0xFFCBEDE0),
          image: DecorationImage(
            image: AssetImage('assets/images/carelink_botanical_bg.png'),
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
        ),
        child: child,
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

