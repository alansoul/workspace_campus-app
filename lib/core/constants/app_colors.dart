import 'package:flutter/material.dart';
import 'package:campus_mobile/core/design_system/orbit_tokens.dart';

/// Backward-compatible color bridge delegating all surface, brand, and semantic
/// colors to the centralized Northstar Orbit Design System tokens.
class AppColors {
  AppColors._();

  static const Color primary = OrbitColors.indigo;
  static const Color primaryDeep = OrbitColors.primaryInk;
  static const Color primaryContainer = Color(0xFFEEEBFE);
  static const Color accentIndigo = OrbitColors.indigo;
  static const Color accentEmerald = OrbitColors.success;
  static const Color accentTeal = OrbitColors.blue;
  static const Color bubbleSentDark = Color(0xFF282461);
  static const Color bubbleLightMint = Color(0xFFECEAFE);
  static const Color chatWallpaperLight = OrbitColors.lightBackground;
  static const Color chatWallpaperDark = OrbitColors.darkBackground;
  static const Color secondary = OrbitColors.primaryInk;
  static const Color background = OrbitColors.lightBackground;
  static const Color surface = OrbitColors.lightSurface;
  static const Color border = OrbitColors.lightBorder;
  static const Color inputFill = OrbitColors.lightSurfaceSecondary;
  static const Color textPrimary = OrbitColors.lightTextPrimary;
  static const Color textSecondary = OrbitColors.lightTextSecondary;
  static const Color success = OrbitColors.success;
  static const Color warning = OrbitColors.warning;
  static const Color error = OrbitColors.error;

  // Dark Orbit Surface Tokens
  static const Color darkBackground = OrbitColors.darkBackground;
  static const Color darkSurface = OrbitColors.darkSurface;
  static const Color darkBorder = OrbitColors.darkBorder;
  static const Color darkInputFill = OrbitColors.darkSurfaceSecondary;
  static const Color darkTextPrimary = OrbitColors.darkTextPrimary;
  static const Color darkTextSecondary = OrbitColors.darkTextSecondary;

  // Unified Orbit Brand Tokens (kept for existing call-site compatibility)
  static const Color auroraPink = Color(0xFFFFEFEA);
  static const Color auroraLavender = Color(0xFFEEEBFE);
  static const Color auroraSky = Color(0xFFEAF1FF);
  static const Color pastelCream = OrbitColors.lightBackground;
  static const Color inkNavy = OrbitColors.primaryInk;
  static const Color petrolTeal = OrbitColors.blue;

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bg(BuildContext context) => context.orbit.background;

  static Color card(BuildContext context) => context.orbit.surface;

  static Color cardBorder(BuildContext context) => context.orbit.border;

  static Color textMain(BuildContext context) => context.orbit.textPrimary;

  static Color textMuted(BuildContext context) => context.orbit.textSecondary;

  static Color pastelPeriwinkle(BuildContext context) => isDark(context)
      ? OrbitColors.darkSurfaceSecondary
      : const Color(0xFFEEEBFE);

  static Color pastelBlush(BuildContext context) => isDark(context)
      ? const Color(0xFF2A2136)
      : const Color(0xFFFFF0EC);

  static Color pastelMint(BuildContext context) => isDark(context)
      ? const Color(0xFF172E2A)
      : const Color(0xFFE6F6F0);

  static Color pastelApricot(BuildContext context) => isDark(context)
      ? const Color(0xFF2F261E)
      : const Color(0xFFFFF5E8);

  static Color pastelSky(BuildContext context) => isDark(context)
      ? const Color(0xFF1A2640)
      : const Color(0xFFEBF2FF);

  static Color pastelHighlightInk(BuildContext context) =>
      context.orbit.primary;
}
