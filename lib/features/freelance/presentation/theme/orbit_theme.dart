import 'package:flutter/material.dart';
import 'package:campus_mobile/core/design_system/orbit_tokens.dart';

/// Delegated alias to the single-source-of-truth Northstar Orbit tokens.
abstract final class OrbitPalette {
  static const Color ink = OrbitColors.primaryInk;
  static const Color indigo = OrbitColors.indigo;
  static const Color indigoBright = OrbitColors.violet;
  static const Color blue = OrbitColors.blue;
  static const Color softViolet = OrbitColors.softViolet;
  static const Color citrus = OrbitColors.lime;
  static const Color coral = OrbitColors.coral;

  static const Color success = OrbitColors.success;
  static const Color warning = OrbitColors.warning;
  static const Color error = OrbitColors.error;
  static const Color info = OrbitColors.info;

  static const Color lightBg = OrbitColors.lightBackground;
  static const Color lightSurface = OrbitColors.lightSurface;
  static const Color lightSurface2 = OrbitColors.lightSurfaceSecondary;
  static const Color lightText = OrbitColors.lightTextPrimary;
  static const Color lightTextSecondary = OrbitColors.lightTextSecondary;
  static const Color lightTextMuted = OrbitColors.lightTextMuted;
  static const Color lightBorder = OrbitColors.lightBorder;

  static const Color darkBg = OrbitColors.darkBackground;
  static const Color darkSurface = OrbitColors.darkSurface;
  static const Color darkSurface2 = OrbitColors.darkSurfaceSecondary;
  static const Color darkElevated = OrbitColors.darkSurfaceElevated;
  static const Color darkText = OrbitColors.darkTextPrimary;
  static const Color darkTextSecondary = OrbitColors.darkTextSecondary;
  static const Color darkTextMuted = OrbitColors.darkTextMuted;
  static const Color darkBorder = OrbitColors.darkBorder;

  static bool isDark(BuildContext context) => context.orbit.isDark;
  static Color bg(BuildContext context) => context.orbit.background;
  static Color surface(BuildContext context) => context.orbit.surface;
  static Color surface2(BuildContext context) => context.orbit.surfaceSecondary;
  static Color elevated(BuildContext context) => context.orbit.surfaceElevated;
  static Color border(BuildContext context) => context.orbit.border;
  static Color text(BuildContext context) => context.orbit.textPrimary;
  static Color textSecondary(BuildContext context) =>
      context.orbit.textSecondary;
  static Color textMuted(BuildContext context) => context.orbit.textMuted;
  static Color primary(BuildContext context) => context.orbit.primary;
  static Color primarySoft(BuildContext context) => context.orbit.primarySoft;

  static TextStyle displayTitle(BuildContext context, {double size = 26}) =>
      OrbitTypography.pageTitle(context).copyWith(fontSize: size);

  static TextStyle sectionTitle(BuildContext context, {double size = 19}) =>
      OrbitTypography.sectionTitle(context).copyWith(fontSize: size);

  static TextStyle cardTitle(BuildContext context, {double size = 16}) =>
      OrbitTypography.cardTitle(context).copyWith(fontSize: size);

  static TextStyle body(BuildContext context, {double size = 14}) =>
      OrbitTypography.body(context).copyWith(fontSize: size);

  static TextStyle secondary(BuildContext context, {double size = 13}) =>
      OrbitTypography.secondary(context).copyWith(fontSize: size);

  static TextStyle meta(BuildContext context, {double size = 12}) =>
      OrbitTypography.meta(context).copyWith(fontSize: size);

  static TextStyle figure(
    BuildContext context, {
    double size = 20,
    Color? color,
  }) =>
      OrbitTypography.figure(context, size: size, color: color);

  static ThemeData buildLocalTheme(BuildContext context) =>
      context.orbit.isDark ? OrbitThemeData.dark() : OrbitThemeData.light();
}
