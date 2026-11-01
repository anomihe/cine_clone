import 'package:flutter/material.dart';

/// Televoris brand colours, matching the web app.
class Brand {
  static const purple = Color(0xFF4F1E93);
  static const violet = Color(0xFF9D6BFF); // accent on dark backgrounds
  static const violetHover = Color(0xFF7C3AED);

  static const ink = Color(0xFF09090C);
  static const surface = Color(0xFF111116);
  static const surface2 = Color(0xFF17171E);
  static const surface3 = Color(0xFF1F1F28);
  static const line = Color(0xFF26262F);

  static const success = Color(0xFF3CCF7A);
  static const danger = Color(0xFFF2555A);
  static const warning = Color(0xFFF5B544);

  /// Display face for headings; Inter carries body text.
  static const display = 'PlusJakartaSans';
  static const body = 'Inter';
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
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const xl = 28.0;
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = dark
      ? const ColorScheme.dark(
          primary: Color(0xFF8B5CF6),
          onPrimary: Colors.white,
          primaryContainer: Color(0xFF221A38),
          onPrimaryContainer: Color(0xFFC4B0FF),
          secondary: Brand.violet,
          onSecondary: Colors.white,
          surface: Brand.ink,
          onSurface: Color(0xFFF4F4F6),
          onSurfaceVariant: Color(0xFF9C9CA8),
          surfaceContainerLowest: Brand.ink,
          surfaceContainerLow: Color(0xFF0E0E13),
          surfaceContainer: Brand.surface,
          surfaceContainerHigh: Brand.surface2,
          surfaceContainerHighest: Brand.surface3,
          outline: Color(0xFF34343F),
          outlineVariant: Brand.line,
          error: Brand.danger,
          onError: Colors.white,
        )
      : const ColorScheme.light(
          primary: Brand.purple,
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFEFE8FB),
          onPrimaryContainer: Brand.purple,
          secondary: Color(0xFF6D28D9),
          onSecondary: Colors.white,
          surface: Color(0xFFF8F7FB),
          onSurface: Color(0xFF0E0E14),
          onSurfaceVariant: Color(0xFF5E5E6B),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Colors.white,
          surfaceContainerHigh: Color(0xFFF3F1F8),
          surfaceContainerHighest: Color(0xFFE9E6F1),
          outline: Color(0xFFD3D0DC),
          outlineVariant: Color(0xFFE7E4EE),
          error: Color(0xFFC42B31),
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
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: text.titleLarge?.copyWith(fontSize: 22),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (s) => TextStyle(
          color: s.contains(WidgetState.error)
              ? scheme.error
              : s.contains(WidgetState.focused)
              ? scheme.primary
              : scheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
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
        shape: RoundedRectangleBorder(borderRadius: md),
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
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: md),
        side: BorderSide(color: scheme.outline),
        foregroundColor: scheme.onSurface,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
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
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: md),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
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
      shape: RoundedRectangleBorder(borderRadius: md),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: text.titleLarge,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: md),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainerHighest,
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: BorderSide(color: scheme.outlineVariant),
      backgroundColor: scheme.surfaceContainerHigh,
      selectedColor: scheme.primaryContainer,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 14,
        color: scheme.onSurface,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      showCheckmark: false,
    ),
  );
}

/// Jakarta for headings with tightened tracking; Inter for everything else.
TextTheme _textTheme(TextTheme t, ColorScheme scheme) {
  TextStyle? head(TextStyle? s, FontWeight w, double tracking) => s?.copyWith(
    fontFamily: Brand.display,
    fontWeight: w,
    letterSpacing: tracking,
    color: scheme.onSurface,
    height: 1.15,
  );
  return t.copyWith(
    displaySmall: head(t.displaySmall, FontWeight.w800, -1.2),
    headlineLarge: head(t.headlineLarge, FontWeight.w800, -1),
    headlineMedium: head(t.headlineMedium, FontWeight.w800, -0.8),
    headlineSmall: head(t.headlineSmall, FontWeight.w800, -0.6),
    titleLarge: head(t.titleLarge, FontWeight.w700, -0.3),
    titleMedium: head(t.titleMedium, FontWeight.w700, -0.1),
    titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    bodyLarge: t.bodyLarge?.copyWith(height: 1.45),
    bodyMedium: t.bodyMedium?.copyWith(height: 1.45),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );
}

/// Status colours that keep readable contrast in both light and dark mode.
extension StatusColors on ColorScheme {
  bool get _dark => brightness == Brightness.dark;
  Color get success => _dark ? Brand.success : const Color(0xFF17803F);
  Color get warning => _dark ? Brand.warning : const Color(0xFF9A5B00);

  /// The signature purple sweep used on primary actions and hero surfaces.
  LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: _dark
        ? const [Color(0xFF6D28D9), Color(0xFFA855F7)]
        : const [Color(0xFF4F1E93), Color(0xFF7C3AED)],
  );
}
