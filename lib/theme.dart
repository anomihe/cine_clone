import 'package:flutter/material.dart';

/// Televoris brand colours, matching the web app.
class Brand {
  static const purple = Color(0xFF4F1E93);
  static const violet = Color(0xFF9D6BFF); // accent on dark backgrounds
  static const violetHover = Color(0xFF7C3AED);

  static const ink = Color(0xFF0B0B0B);
  static const surface = Color(0xFF161616);
  static const surface2 = Color(0xFF1B1B1B);
  static const surface3 = Color(0xFF222222);
  static const line = Color(0xFF2A2A2A);

  static const success = Color(0xFF3CCF7A);
  static const danger = Color(0xFFF2555A);
  static const warning = Color(0xFFF5B544);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = dark
      ? const ColorScheme.dark(
          primary: Color(0xFF8B5CF6),
          onPrimary: Colors.white,
          primaryContainer: Color(0x248B5CF6),
          onPrimaryContainer: Brand.violet,
          secondary: Brand.violet,
          onSecondary: Colors.white,
          surface: Brand.ink,
          onSurface: Color(0xFFF4F4F2),
          onSurfaceVariant: Color(0xFFA6A6A1),
          surfaceContainerLowest: Brand.ink,
          surfaceContainerLow: Brand.surface,
          surfaceContainer: Brand.surface,
          surfaceContainerHigh: Brand.surface2,
          surfaceContainerHighest: Brand.surface3,
          outline: Color(0xFF383838),
          outlineVariant: Brand.line,
          error: Brand.danger,
          onError: Colors.white,
        )
      : const ColorScheme.light(
          primary: Brand.purple,
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFEDE4FA),
          onPrimaryContainer: Brand.purple,
          secondary: Color(0xFF5B21B6),
          onSecondary: Colors.white,
          surface: Color(0xFFF7F6FA),
          onSurface: Color(0xFF0B0B0B),
          onSurfaceVariant: Color(0xFF4E4E48),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Colors.white,
          surfaceContainerHigh: Color(0xFFF3F1F7),
          surfaceContainerHighest: Color(0xFFE9E6F0),
          outline: Color(0xFFCBCBC1),
          outlineVariant: Color(0xFFE2E2DA),
          error: Color(0xFFC42B31),
          onError: Colors.white,
        );

  final radius = BorderRadius.circular(14);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
  );

  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHigh,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.error),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        side: BorderSide(color: scheme.outline),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: scheme.primaryContainer,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStatePropertyAll(
        base.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: BorderSide(color: scheme.outlineVariant),
    ),
  );
}

/// Status colours that keep readable contrast in both light and dark mode.
extension StatusColors on ColorScheme {
  bool get _dark => brightness == Brightness.dark;
  Color get success => _dark ? Brand.success : const Color(0xFF17803F);
  Color get warning => _dark ? Brand.warning : const Color(0xFF9A5B00);
}
