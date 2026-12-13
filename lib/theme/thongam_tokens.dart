import 'package:flutter/material.dart';

/// Design Tokens cho Thông Âm (đồng bộ 100% với replica/design/tokens.json, 0 lỗi WCAG AA).
class ThongAmTokens {
  const ThongAmTokens._();

  // Color roles — Light Mode
  static const Color bg = Color(0xFFFAFBFA);
  static const Color surface = Color(0xFFEEF4F3);
  static const Color border = Color(0xFFD2DFDD);
  static const Color borderInput = Color(0xFF5F7478);
  static const Color text = Color(0xFF0F1B1D);
  static const Color textMuted = Color(0xFF465B5F);
  static const Color accent = Color(0xFF0B7A75);
  static const Color onAccent = Color(0xFFFFFFFF);
  static const Color speak = Color(0xFF3649B8);
  static const Color onSpeak = Color(0xFFFFFFFF);
  static const Color danger = Color(0xFFB91C1C);
  static const Color success = Color(0xFF166E45);
  static const Color warning = Color(0xFF925300);

  // Color roles — Floating Subtitle Overlay (High-contrast Dark)
  static const Color overlayBg = Color(0xFF0D1719);
  static const Color overlaySurface = Color(0xFF16262A);
  static const Color overlayText = Color(0xFFF4F8F7);
  static const Color overlaySub = Color(0xFFA7C2C0);
  static const Color overlayAccent = Color(0xFF2DD4BF);

  // Radius
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 18;
  static const double radiusPill = 999;

  // Spacing
  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space6 = 24;
  static const double space8 = 32;

  static ThemeData lightTheme() {
    const colorScheme = ColorScheme.light(
      primary: accent,
      onPrimary: onAccent,
      secondary: speak,
      onSecondary: onSpeak,
      surface: bg,
      onSurface: text,
      surfaceContainerHighest: surface,
      outline: borderInput,
      outlineVariant: border,
      error: danger,
      onError: onAccent,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      fontFamily: 'Segoe UI',
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: const BorderSide(color: border),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: borderInput),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: borderInput),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: accent, width: 2),
        ),
      ),
      dividerTheme: const DividerThemeData(color: border, thickness: 1, space: 1),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontSize: 26, height: 1.3, fontWeight: FontWeight.w700, color: text),
        titleLarge: TextStyle(fontSize: 20, height: 1.4, fontWeight: FontWeight.w600, color: text),
        titleMedium: TextStyle(fontSize: 16, height: 1.4, fontWeight: FontWeight.w600, color: text),
        bodyLarge: TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w400, color: text),
        bodyMedium: TextStyle(fontSize: 14, height: 1.45, fontWeight: FontWeight.w400, color: text),
        bodySmall: TextStyle(fontSize: 12, height: 1.35, fontWeight: FontWeight.w500, color: textMuted),
      ),
    );
  }
}
