import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;

import '../widgets/post_login_background.dart';
import 'carelink_colors.dart';

/// Extra brand tones derived from the existing CareLink palette.
const emerald = Color(0xFF0D9367);
const tealDeep = Color(0xFF005748);
const ink = Color(0xFF0B1437);
const surfaceWhite = Color(0xFFF0FBF5);
const softShadow = Color(0x1A0A5C49);

/// The brand gradient used on primary buttons, hero cards and highlights.
const brandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0D9367), Color(0xFF07845E), Color(0xFF005748)],
  stops: [0, .55, 1],
);

/// A softer gradient for large hero panels.
const heroGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF159B70), Color(0xFF087A58), Color(0xFF005749)],
);

List<BoxShadow> elevatedShadow([double strength = 1]) => [
  BoxShadow(
    color: const Color(0xFF0A5C49).withValues(alpha: .10 * strength),
    blurRadius: 24,
    offset: const Offset(0, 10),
  ),
  BoxShadow(
    color: const Color(0xFF0A5C49).withValues(alpha: .05 * strength),
    blurRadius: 6,
    offset: const Offset(0, 2),
  ),
];

/// Application-wide Material 3 theme. Keeps the mint / green / navy identity and
/// upgrades typography, shapes, inputs, buttons and overlays so every screen
/// (including ones built from default widgets) looks consistent and modern.
ThemeData buildCareLinkTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: green,
        brightness: Brightness.light,
      ).copyWith(
        primary: green,
        onPrimary: Colors.white,
        secondary: deepMint,
        tertiary: const Color(0xFFB08D4A),
        surface: surfaceWhite,
        onSurface: navy,
        surfaceTint: Colors.transparent,
        error: danger,
        outline: cardBorder,
        outlineVariant: const Color(0xFFDDEFE7),
      );

  const radius = 22.0;
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Roboto',
  );
  final text = base.textTheme.apply(bodyColor: navy, displayColor: navy);

  return base.copyWith(
    scaffoldBackgroundColor: const Color(0xFFCBEDE0),
    visualDensity: VisualDensity.standard,
    splashFactory: InkRipple.splashFactory,
    textTheme: text.copyWith(
      displaySmall: text.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.5,
      ),
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.4,
      ),
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.3,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.2,
      ),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.45),
      bodySmall: text.bodySmall?.copyWith(color: muted, height: 1.4),
      labelLarge: text.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: .2,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: navy,
        fontSize: 19,
        fontWeight: FontWeight.w800,
        letterSpacing: -.2,
      ),
    ),
    // Frosted white cards, as in the CareLink design.
    cardTheme: CardThemeData(
      color: const Color(0xDAF0FCF6),
      elevation: 3,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shadowColor: const Color(0x330A5C49),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xF2FFFFFF)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: green,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFB9D3CA),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
        elevation: 0,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: green,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        shape: const StadiumBorder(),
        elevation: 2,
        shadowColor: softShadow,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: deepMint,
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        side: const BorderSide(color: Color(0xFF9FD3C1), width: 1.2),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: green,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
        shape: const StadiumBorder(),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: navy),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: green,
      foregroundColor: Colors.white,
      shape: StadiumBorder(),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xDDF0FCF6),
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      hintStyle: const TextStyle(color: Color(0xFF58736D)),
      labelStyle: const TextStyle(color: muted),
      floatingLabelStyle: const TextStyle(
        color: green,
        fontWeight: FontWeight.w600,
      ),
      prefixIconColor: deepMint,
      suffixIconColor: muted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: const BorderSide(color: cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: const BorderSide(color: cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: const BorderSide(color: green, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: const BorderSide(color: danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: const BorderSide(color: danger, width: 1.6),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: glassMint,
      selectedColor: const Color(0xFFCDEFE2),
      side: const BorderSide(color: cardBorder),
      shape: const StadiumBorder(),
      labelStyle: const TextStyle(
        color: navy,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      secondaryLabelStyle: const TextStyle(
        color: tealDeep,
        fontWeight: FontWeight.w700,
      ),
      checkmarkColor: tealDeep,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surfaceWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      titleTextStyle: const TextStyle(
        color: navy,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
      contentTextStyle: const TextStyle(
        color: muted,
        fontSize: 14.5,
        height: 1.45,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: surfaceWhite,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Color(0xFFB7D9CC),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      actionTextColor: const Color(0xFF7FE3C4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: deepMint,
      titleTextStyle: const TextStyle(
        color: navy,
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
      subtitleTextStyle: const TextStyle(
        color: muted,
        fontSize: 13,
        height: 1.35,
      ),
      shape: rounded,
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0xFFDCEFE7),
      thickness: 1,
      space: 24,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: green,
      linearTrackColor: Color(0xFFD4EFE5),
      circularTrackColor: Color(0xFFD4EFE5),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? green : null,
      ),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? green : muted,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? Colors.white : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? green : null,
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: tealDeep,
      unselectedLabelColor: muted,
      indicatorColor: green,
      labelStyle: TextStyle(fontWeight: FontWeight.w800),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: Color(0xFFC6EBDD),
      selectedIconTheme: IconThemeData(color: tealDeep),
      unselectedIconTheme: IconThemeData(color: navy),
      selectedLabelTextStyle: TextStyle(
        color: tealDeep,
        fontWeight: FontWeight.w800,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: muted,
        fontWeight: FontWeight.w600,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: ink.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
    ),
    // Every page is drawn on the CareLink mint-and-leaves background.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _CareLinkPageTransitions(
          ZoomPageTransitionsBuilder(),
        ),
        TargetPlatform.iOS: _CareLinkPageTransitions(
          CupertinoPageTransitionsBuilder(),
        ),
        TargetPlatform.macOS: _CareLinkPageTransitions(
          CupertinoPageTransitionsBuilder(),
        ),
        TargetPlatform.windows: _CareLinkPageTransitions(
          ZoomPageTransitionsBuilder(),
        ),
        TargetPlatform.linux: _CareLinkPageTransitions(
          ZoomPageTransitionsBuilder(),
        ),
        TargetPlatform.fuchsia: _CareLinkPageTransitions(
          ZoomPageTransitionsBuilder(),
        ),
      },
    ),
  );
}

/// Wraps each page in [PostLoginBackground] so every screen, including
/// secondary pages, gets the same background while keeping the platform
/// transition animation.
class _CareLinkPageTransitions extends PageTransitionsBuilder {
  const _CareLinkPageTransitions(this.inner);

  final PageTransitionsBuilder inner;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => inner.buildTransitions<T>(
    route,
    context,
    animation,
    secondaryAnimation,
    PostLoginBackground(child: child),
  );
}
