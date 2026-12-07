import 'package:flutter/material.dart';

/// Northstar Orbit Design System — Centralized Freelance Color & Typography Tokens.
/// Matches the web Northstar Orbit specification across Light & Dark themes
/// for Android, Windows Desktop, and Flutter Web without disturbing non-freelance modules.
abstract final class OrbitPalette {
  // Brand accents
  static const Color ink = Color(0xFF14172B);
  static const Color indigo = Color(0xFF6558F5);
  static const Color indigoBright = Color(0xFF8177FF);
  static const Color blue = Color(0xFF3D7BFA);
  static const Color softViolet = Color(0xFFA394FF);
  static const Color citrus = Color(0xFFD2F36B);
  static const Color coral = Color(0xFFFF8B75);

  // Semantic colors
  static const Color success = Color(0xFF238A69);
  static const Color warning = Color(0xFFBC7A22);
  static const Color error = Color(0xFFD84F63);
  static const Color info = Color(0xFF3F78D8);

  // Light theme surfaces & text
  static const Color lightBg = Color(0xFFF5F6FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurface2 = Color(0xFFEEF0F6);
  static const Color lightText = Color(0xFF14172B);
  static const Color lightTextSecondary = Color(0xFF74788B);
  static const Color lightTextMuted = Color(0xFF9599AB);
  static const Color lightBorder = Color(0xFFE5E7EF);

  // Dark theme surfaces & text
  static const Color darkBg = Color(0xFF0E1224);
  static const Color darkSurface = Color(0xFF171C32);
  static const Color darkSurface2 = Color(0xFF202743);
  static const Color darkElevated = Color(0xFF252C47);
  static const Color darkText = Color(0xFFF4F5FA);
  static const Color darkTextSecondary = Color(0xFFA0A6BE);
  static const Color darkTextMuted = Color(0xFF7B829D);
  static const Color darkBorder = Color(0xFF303752);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bg(BuildContext context) => isDark(context) ? darkBg : lightBg;
  static Color surface(BuildContext context) =>
      isDark(context) ? darkSurface : lightSurface;
  static Color surface2(BuildContext context) =>
      isDark(context) ? darkSurface2 : lightSurface2;
  static Color elevated(BuildContext context) =>
      isDark(context) ? darkElevated : lightSurface;
  static Color border(BuildContext context) =>
      isDark(context) ? darkBorder : lightBorder;
  static Color text(BuildContext context) =>
      isDark(context) ? darkText : lightText;
  static Color textSecondary(BuildContext context) =>
      isDark(context) ? darkTextSecondary : lightTextSecondary;
  static Color textMuted(BuildContext context) =>
      isDark(context) ? darkTextMuted : lightTextMuted;
  static Color primary(BuildContext context) =>
      isDark(context) ? indigoBright : indigo;
  static Color primarySoft(BuildContext context) => primary(context).withValues(
        alpha: isDark(context) ? 0.16 : 0.10,
      );

  static TextStyle displayTitle(BuildContext context, {double size = 26}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.18,
        color: text(context),
      );

  static TextStyle sectionTitle(BuildContext context, {double size = 19}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        height: 1.25,
        color: text(context),
      );

  static TextStyle cardTitle(BuildContext context, {double size = 16}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: text(context),
      );

  static TextStyle body(BuildContext context, {double size = 14}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: text(context),
      );

  static TextStyle secondary(BuildContext context, {double size = 13}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: textSecondary(context),
      );

  static TextStyle meta(BuildContext context, {double size = 12}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: textMuted(context),
      );

  static TextStyle figure(
    BuildContext context, {
    double size = 20,
    Color? color,
  }) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: color ?? text(context),
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static ThemeData buildLocalTheme(BuildContext context) {
    final base = Theme.of(context);
    final dark = isDark(context);
    final p = primary(context);
    return base.copyWith(
      scaffoldBackgroundColor: bg(context),
      cardColor: surface(context),
      dividerColor: border(context),
      colorScheme: base.colorScheme.copyWith(
        primary: p,
        secondary: blue,
        surface: surface(context),
        onSurface: text(context),
        error: error,
        outline: border(context),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface(context),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border(context)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text(context),
          side: BorderSide(color: border(context)),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      snackBarTheme: base.snackBarTheme.copyWith(
        backgroundColor: dark ? darkElevated : ink,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
      ),
    );
  }
}
