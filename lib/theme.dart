import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Brand colours. Keep in step with tool/brand/generate_brand_assets.ps1.
/// The signature pink leads; tangerine and sun appear only in the logo.
/// Surfaces stay neutral charcoal so the pink carries the brand.
class Brand {
  /// Hot pink to tangerine is the signature (logo tile and launch screen).
  static const pink = Color(0xFFFF2E7E);
  static const orange = Color(0xFFFF8A1F);
  static const sun = Color(0xFFFFD23F);

  /// Accent for text and fills on light backgrounds.
  static const deep = Color(0xFFC0104F);

  /// Accent that reads on dark backgrounds.
  static const accent = Color(0xFFFF5C8F);

  /// Solid fill behind white button labels (AA contrast with white).
  static const accentStrong = Color(0xFFE8175D);
  static const soft = Color(0xFFFFA26B);
  static const pop = Color(0xFFFFB020);
  static const cool = Color(0xFF3D7BFF);

  /// Neutral charcoal surfaces for dark mode.
  static const ink = Color(0xFF141217);
  static const surface = Color(0xFF1D1A20);
  static const surface2 = Color(0xFF262228);
  static const surface3 = Color(0xFF2F2A31);
  static const line = Color(0xFF373137);

  /// The splash and native launch screens use this regardless of theme.
  static const launch = Color(0xFFE8175D);

  static const success = Color(0xFF6CC497);
  static const danger = Color(0xFFEF6F5E);
  static const warning = Color(0xFFE0B05C);

  /// One family throughout; hierarchy comes from size and weight.
  static const display = 'DMSans';
  static const body = 'DMSans';
}

/// Spacing scale (4pt grid) and corner radii shared by every screen.
class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  static const page = EdgeInsets.fromLTRB(20, 8, 20, 32);
}

class Radii {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
}

/// Durations and curves, so every transition in the app moves the same way.
class Motion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 480);

  /// Material 3 "emphasized" easing for things entering the screen.
  static const enter = Cubic(0.05, 0.7, 0.1, 1.0);
  static const exit = Cubic(0.3, 0.0, 0.8, 0.15);
  static const standard = Curves.easeInOutCubicEmphasized;
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = dark
      ? const ColorScheme.dark(
          primary: Brand.accentStrong,
          onPrimary: Colors.white,
          primaryContainer: Color(0xFF3A1430),
          onPrimaryContainer: Color(0xFFFFB8CF),
          secondary: Color(0xFFC3B8B5),
          onSecondary: Color(0xFF1D1A20),
          tertiary: Brand.sun,
          onTertiary: Color(0xFF231B0C),
          surface: Brand.ink,
          onSurface: Color(0xFFF8F1E9),
          onSurfaceVariant: Color(0xFFB0A5A2),
          surfaceContainerLowest: Color(0xFF100E12),
          surfaceContainerLow: Color(0xFF19171C),
          surfaceContainer: Brand.surface,
          surfaceContainerHigh: Brand.surface2,
          surfaceContainerHighest: Brand.surface3,
          outline: Color(0xFF4A4349),
          outlineVariant: Brand.line,
          error: Brand.danger,
          onError: Colors.white,
        )
      : const ColorScheme.light(
          primary: Brand.accentStrong,
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFFFE1EA),
          onPrimaryContainer: Color(0xFF8A0A36),
          secondary: Color(0xFF6B6268),
          onSecondary: Colors.white,
          tertiary: Color(0xFF8A6A2E),
          onTertiary: Colors.white,
          surface: Color(0xFFF6F5F7),
          onSurface: Color(0xFF1A1726),
          onSurfaceVariant: Color(0xFF66636E),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Color(0xFFFAFAFB),
          surfaceContainer: Colors.white,
          surfaceContainerHigh: Color(0xFFEFEEF2),
          surfaceContainerHighest: Color(0xFFE6E5EB),
          outline: Color(0xFFD2D0D9),
          outlineVariant: Color(0xFFE4E3E9),
          error: Color(0xFFB3261E),
          onError: Colors.white,
        );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    fontFamily: Brand.body,
  );
  final text = _textTheme(base.textTheme, scheme);
  final md = BorderRadius.circular(Radii.md);

  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: md,
    borderSide: BorderSide(color: c, width: w),
  );

  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: scheme.surface,
    splashFactory: InkRipple.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: text.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHigh,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      labelStyle: TextStyle(
        fontFamily: Brand.body,
        color: scheme.onSurfaceVariant,
      ),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (s) => TextStyle(
          color: s.contains(WidgetState.error)
              ? scheme.error
              : s.contains(WidgetState.focused)
              ? scheme.primary
              : scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
      prefixIconColor: WidgetStateColor.resolveWith(
        (s) => s.contains(WidgetState.focused)
            ? scheme.primary
            : scheme.onSurfaceVariant,
      ),
      hintStyle: TextStyle(color: scheme.onSurfaceVariant),
      border: border(Colors.transparent),
      enabledBorder: border(scheme.outlineVariant),
      focusedBorder: border(scheme.primary, 1.6),
      errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 1.6),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.md)),
        ),
        textStyle: const TextStyle(
          fontFamily: Brand.body,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.md)),
        ),
        side: BorderSide(color: scheme.outline),
        foregroundColor: scheme.onSurface,
        textStyle: const TextStyle(
          fontFamily: Brand.body,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.md)),
        ),
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: Brand.body,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(
          fontFamily: Brand.body,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: scheme.surfaceContainerHigh,
        selectedBackgroundColor: scheme.primary,
        selectedForegroundColor: scheme.onPrimary,
        foregroundColor: scheme.onSurfaceVariant,
        side: BorderSide(color: scheme.outlineVariant),
        minimumSize: const Size(0, 44),
        textStyle: const TextStyle(
          fontFamily: Brand.body,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.md)),
        ),
      ),
    ),
    // The shell draws the frosted container; the bar itself stays clear.
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: Colors.transparent,
      indicatorColor: scheme.onSurface.withValues(alpha: dark ? 0.08 : 0.06),
      indicatorShape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.md)),
      ),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: Brand.body,
          fontSize: 11.5,
          letterSpacing: 0.1,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      iconColor: scheme.onSurfaceVariant,
      titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      subtitleTextStyle: text.bodySmall?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? Brand.surface3 : const Color(0xFF1D1A20),
      contentTextStyle: const TextStyle(
        fontFamily: Brand.body,
        color: Colors.white,
        fontWeight: FontWeight.w500,
      ),
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: md),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.xl),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      titleTextStyle: text.titleLarge,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: scheme.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: md,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainerHighest,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.surfaceContainerHighest,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: dark ? Brand.surface3 : const Color(0xFF1D1A20),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(
        fontFamily: Brand.body,
        color: Colors.white,
        fontSize: 12,
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.sm)),
      ),
      side: BorderSide(color: scheme.outlineVariant),
      backgroundColor: scheme.surfaceContainerHigh,
      selectedColor: scheme.primaryContainer,
      labelStyle: TextStyle(
        fontFamily: Brand.body,
        fontWeight: FontWeight.w600,
        fontSize: 14,
        color: scheme.onSurface,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      showCheckmark: false,
    ),
  );
}

/// One family; hierarchy from size and a restrained weight scale.
TextTheme _textTheme(TextTheme t, ColorScheme scheme) {
  TextStyle? head(TextStyle? s, FontWeight w, double tracking) => s?.copyWith(
    fontFamily: Brand.display,
    fontWeight: w,
    letterSpacing: tracking,
    color: scheme.onSurface,
    height: 1.2,
  );
  return t.copyWith(
    displaySmall: head(t.displaySmall, FontWeight.w600, -0.8),
    headlineLarge: head(t.headlineLarge, FontWeight.w600, -0.6),
    headlineMedium: head(t.headlineMedium, FontWeight.w600, -0.5),
    headlineSmall: head(t.headlineSmall, FontWeight.w600, -0.3),
    titleLarge: head(t.titleLarge, FontWeight.w600, -0.2),
    titleMedium: head(t.titleMedium, FontWeight.w600, -0.1),
    titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    bodyLarge: t.bodyLarge?.copyWith(height: 1.5),
    bodyMedium: t.bodyMedium?.copyWith(height: 1.45),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );
}

/// Status colours and brand surfaces that hold up in both light and dark mode.
extension StatusColors on ColorScheme {
  bool get _dark => brightness == Brightness.dark;
  Color get success => _dark ? Brand.success : const Color(0xFF2E7D57);
  Color get warning => _dark ? Brand.warning : const Color(0xFF8A5A12);

  /// Fill for primary actions. Deliberately flat: the accent is the signal,
  /// not decoration. Pair with [onPrimary] for labels.
  LinearGradient get brandGradient =>
      LinearGradient(colors: [primary, primary]);

  /// Fill for the few places that carry the accent as a surface (logo tile,
  /// selected states). Flat, like [brandGradient].
  LinearGradient get heroGradient => LinearGradient(colors: [primary, primary]);

  /// Fill for floating chrome (nav bar, composer): opaque, so text behind
  /// never competes with it.
  Color get glass => surfaceContainer;

  /// Kept for call sites; the design uses no coloured shadows.
  List<BoxShadow> glow([double strength = 1]) => const [];

  /// Neutral lift for floating surfaces such as sheets and menus.
  List<BoxShadow> get lift => [
    BoxShadow(
      color: Colors.black.withValues(alpha: _dark ? 0.28 : 0.06),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
  ];
}
