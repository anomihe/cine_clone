import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Brand colours. Keep in step with tool/brand/generate_brand_assets.ps1.
class Brand {
  /// Hot pink → tangerine is the signature; sun yellow is the spark.
  static const pink = Color(0xFFFF2E7E);
  static const orange = Color(0xFFFF8A1F);
  static const sun = Color(0xFFFFD23F);

  /// Deep raspberry: brand colour for text and fills on light backgrounds.
  static const deep = Color(0xFFC0104F);

  /// Bright pink that reads on dark backgrounds.
  static const accent = Color(0xFFFF5C8F);

  /// Solid fill behind white button labels.
  static const accentStrong = Color(0xFFE8175D);
  static const soft = Color(0xFFFFA26B);
  static const pop = Color(0xFFFFB020);
  static const cool = Color(0xFF3D7BFF);

  /// Midnight navy surfaces for dark mode.
  static const ink = Color(0xFF0B1020);
  static const surface = Color(0xFF121A2E);
  static const surface2 = Color(0xFF18223A);
  static const surface3 = Color(0xFF212C47);
  static const line = Color(0xFF2A3554);

  /// The splash and native launch screens use this regardless of theme.
  static const launch = Color(0xFFE8175D);

  static const success = Color(0xFF19C98F);
  static const danger = Color(0xFFFF4D4F);
  static const warning = Color(0xFFFFB020);

  /// Display face for headings; DM Sans carries body text.
  static const display = 'BricolageGrotesque';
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
  static const sm = 12.0;
  static const md = 18.0;
  static const lg = 26.0;
  static const xl = 34.0;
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
          primary: Color(0xFFFF4F86),
          onPrimary: Colors.white,
          primaryContainer: Color(0xFF3A1430),
          onPrimaryContainer: Color(0xFFFFB8CF),
          secondary: Brand.orange,
          onSecondary: Color(0xFF1A0E00),
          tertiary: Brand.sun,
          onTertiary: Color(0xFF221A00),
          surface: Brand.ink,
          onSurface: Color(0xFFF4F6FC),
          onSurfaceVariant: Color(0xFF9AA3BD),
          surfaceContainerLowest: Brand.ink,
          surfaceContainerLow: Color(0xFF0F1526),
          surfaceContainer: Brand.surface,
          surfaceContainerHigh: Brand.surface2,
          surfaceContainerHighest: Brand.surface3,
          outline: Color(0xFF39456A),
          outlineVariant: Brand.line,
          error: Brand.danger,
          onError: Colors.white,
        )
      : const ColorScheme.light(
          primary: Brand.accentStrong,
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFFFE1EA),
          onPrimaryContainer: Color(0xFF8A0A36),
          secondary: Color(0xFFE86A00),
          onSecondary: Colors.white,
          tertiary: Color(0xFF2F6BFF),
          onTertiary: Colors.white,
          surface: Color(0xFFFFF8F3),
          onSurface: Color(0xFF1A1426),
          onSurfaceVariant: Color(0xFF6B6078),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Colors.white,
          surfaceContainerHigh: Color(0xFFFFEFE6),
          surfaceContainerHighest: Color(0xFFFFE3D6),
          outline: Color(0xFFEBCFC0),
          outlineVariant: Color(0xFFF6E4DA),
          error: Color(0xFFC4262E),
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
    splashFactory: InkSparkle.splashFactory,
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
        fontSize: 24,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: dark ? BorderSide(color: scheme.outlineVariant) : BorderSide.none,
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
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: Brand.display,
          fontWeight: FontWeight.w700,
          fontSize: 16,
          letterSpacing: -0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: const StadiumBorder(),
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
        shape: const StadiumBorder(),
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
        shape: const StadiumBorder(),
      ),
    ),
    // The shell draws the frosted container; the bar itself stays clear.
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: Colors.transparent,
      indicatorColor: scheme.primary.withValues(alpha: dark ? 0.24 : 0.14),
      indicatorShape: const StadiumBorder(),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? (dark ? const Color(0xFFFFB8CF) : scheme.primary)
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: Brand.body,
          fontSize: 11.5,
          letterSpacing: 0.1,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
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
      backgroundColor: dark ? Brand.surface3 : const Color(0xFF1A1426),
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
        color: dark ? Brand.surface3 : const Color(0xFF1A1426),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(
        fontFamily: Brand.body,
        color: Colors.white,
        fontSize: 12,
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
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

/// Bricolage for headings with tightened tracking; DM Sans for everything else.
TextTheme _textTheme(TextTheme t, ColorScheme scheme) {
  TextStyle? head(TextStyle? s, FontWeight w, double tracking) => s?.copyWith(
    fontFamily: Brand.display,
    fontWeight: w,
    letterSpacing: tracking,
    color: scheme.onSurface,
    height: 1.15,
  );
  return t.copyWith(
    displaySmall: head(t.displaySmall, FontWeight.w800, -1.4),
    headlineLarge: head(t.headlineLarge, FontWeight.w800, -1.2),
    headlineMedium: head(t.headlineMedium, FontWeight.w800, -1),
    headlineSmall: head(t.headlineSmall, FontWeight.w800, -0.6),
    titleLarge: head(t.titleLarge, FontWeight.w700, -0.3),
    titleMedium: head(t.titleMedium, FontWeight.w700, -0.1),
    titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    bodyLarge: t.bodyLarge?.copyWith(height: 1.5),
    bodyMedium: t.bodyMedium?.copyWith(height: 1.45),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );
}

/// Status colours and brand surfaces that hold up in both light and dark mode.
extension StatusColors on ColorScheme {
  bool get _dark => brightness == Brightness.dark;
  Color get success => _dark ? Brand.success : const Color(0xFF0E8A5F);
  Color get warning => _dark ? Brand.warning : const Color(0xFF9A5B00);

  /// The signature pink-to-tangerine sweep on primary actions. Dark enough
  /// at both ends to carry white labels.
  LinearGradient get brandGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE8175D), Color(0xFFF4511E)],
  );

  /// A richer three-stop sweep for hero cards and headline accents.
  LinearGradient get heroGradient => const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE8175D), Color(0xFFFF4E3A), Color(0xFFFF8A1F)],
    stops: [0, 0.5, 1],
  );

  /// Frosted panel fill for floating chrome (nav bar, composer).
  Color get glass => _dark
      ? const Color(0xFF121A2E).withValues(alpha: 0.82)
      : Colors.white.withValues(alpha: 0.86);

  /// A soft coloured shadow under raised brand elements.
  List<BoxShadow> glow([double strength = 1]) => [
    BoxShadow(
      color: primary.withValues(alpha: (_dark ? 0.38 : 0.26) * strength),
      blurRadius: 28 * strength,
      offset: Offset(0, 10 * strength),
    ),
  ];

  /// Neutral lift for floating surfaces.
  List<BoxShadow> get lift => [
    BoxShadow(
      color: Colors.black.withValues(alpha: _dark ? 0.45 : 0.08),
      blurRadius: 30,
      offset: const Offset(0, 12),
    ),
  ];
}
