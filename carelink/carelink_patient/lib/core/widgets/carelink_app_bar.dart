import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/carelink_colors.dart';

/// Floating glass top bar used on every CareLink page (back button, title,
/// actions), matching the rounded header of the main tabs.
///
/// It accepts the same common arguments as [AppBar] so pages can switch over
/// without other changes. Colour and elevation arguments are accepted but the
/// CareLink glass style is always used.
class CareLinkAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CareLinkAppBar({
    super.key,
    this.title,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.showLogo = false,
    this.bottom,
    this.backgroundColor,
    this.foregroundColor,
    this.elevation,
    this.scrolledUnderElevation,
    this.centerTitle,
    this.titleSpacing,
  });

  final Widget? title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;

  /// Shows the CareLink logo at the start of the bar (AI Assistant style).
  final bool showLogo;
  final PreferredSizeWidget? bottom;

  // Accepted for drop-in compatibility with AppBar.
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double? elevation;
  final double? scrolledUnderElevation;
  final bool? centerTitle;
  final double? titleSpacing;

  static const double _barHeight = 60;

  @override
  Size get preferredSize =>
      Size.fromHeight(_barHeight + 16 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final Widget? leadWidget =
        leading ??
        (automaticallyImplyLeading && Navigator.of(context).canPop()
            ? IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null);

    final logo = Image.asset(
      'assets/images/carelink_logo.png',
      width: 118,
      height: 34,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      errorBuilder: (_, _, _) => const Text(
        'CareLink',
        style: TextStyle(
          color: navy,
          fontWeight: FontWeight.w800,
          fontSize: 20,
        ),
      ),
    );

    final titleWidget = DefaultTextStyle.merge(
      style: const TextStyle(
        color: navy,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -.2,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      child: title ?? const SizedBox.shrink(),
    );

    final bar = Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0A5C49).withValues(alpha: .10),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Material(
              color: Colors.white.withValues(alpha: .82),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: const BorderSide(color: Color(0xEFFFFFFF)),
              ),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: _barHeight,
                child: IconTheme.merge(
                  data: const IconThemeData(color: navy),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: leadWidget == null ? 16 : 4,
                      right: 6,
                    ),
                    child: Row(
                      children: [
                        if (leadWidget != null) leadWidget,
                        if (showLogo) ...[
                          logo,
                          if (title != null)
                            Container(
                              width: 1,
                              height: 26,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              color: cardBorder,
                            ),
                        ],
                        Expanded(child: titleWidget),
                        ...?actions,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return SafeArea(
      bottom: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [bar, if (bottom != null) bottom!],
      ),
    );
  }
}
