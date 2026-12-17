// ============================================================================
// app_colors.dart
// Purpose: Centralized color palette tokens and brightness-aware helper methods
//          for Light, Dark Obsidian, and Pastel Bento surfaces.
// Role in app: Referenced directly by screens, cards, chat bubbles, and theme
//              builders across both mobile and desktop layouts.
// ============================================================================

import 'package:flutter/material.dart';

/// Static color token registry and `BuildContext`-aware surface helpers.
class AppColors {
  /// Private constructor prevents instantiation; use static colors and helpers directly.
  AppColors._();

  // Brand & Primary Accent Tokens
  static const Color primary = Color(0xFF0B57D0);
  static const Color primaryDeep = Color(0xFF1E40AF);
  static const Color primaryContainer = Color(0xFFEFF6FF);
  static const Color accentIndigo = Color(0xFF4F46E5);
  static const Color accentEmerald = Color(0xFF008069);
  static const Color accentTeal = Color(0xFF00A884);

  // Chat Bubble & Wallpaper Tokens
  static const Color bubbleSentDark = Color(0xFF005C4B);
  static const Color bubbleLightMint = Color(0xFFD9FDD3);
  static const Color chatWallpaperLight = Color(0xFFEFEAE2);
  static const Color chatWallpaperDark = Color(0xFF0B141A);

  // Light Mode Surfaces, Neutrals & Semantic Status Colors
  static const Color secondary = Color(0xFF0F172A);
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE2E8F0);
  static const Color inputFill = Color(0xFFF4F6FB);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);

  // Dark Obsidian Surface Tokens
  static const Color darkBackground = Color(0xFF070A11);
  static const Color darkSurface = Color(0xFF0F1523);
  static const Color darkBorder = Color(0xFF1E293B);
  static const Color darkInputFill = Color(0xFF161F33);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // Fluid Pastel Studio Bento Colors (Inspired by modern pastel Bento UI)
  static const Color auroraPink = Color(0xFFFDE7F3);
  static const Color auroraLavender = Color(0xFFEEF2FF);
  static const Color auroraSky = Color(0xFFE0F2FE);
  static const Color pastelCream = Color(0xFFF6F3FA);
  static const Color inkNavy = Color(0xFF1A192E);
  static const Color petrolTeal = Color(0xFF0E4D64);

  // Theme-Aware Dynamic Color Helpers (adapt automatically to active Theme brightness)

  /// Returns `true` when the nearest `Theme` in `context` is in dark mode.
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// Primary scaffold background color (`darkBackground` in dark mode, `pastelCream` in light).
  static Color bg(BuildContext context) =>
      isDark(context) ? darkBackground : pastelCream;

  /// Elevated card surface color (`darkSurface` in dark mode, white in light).
  static Color card(BuildContext context) =>
      isDark(context) ? darkSurface : Colors.white;

  /// Subtle hairline border color for cards and bento panels.
  static Color cardBorder(BuildContext context) =>
      isDark(context) ? darkBorder : const Color(0xFFEAE5F3);

  /// High-contrast primary body/heading text color for the current theme.
  static Color textMain(BuildContext context) =>
      isDark(context) ? darkTextPrimary : inkNavy;

  /// Secondary/muted caption and metadata text color for the current theme.
  static Color textMuted(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textSecondary;

  /// Soft periwinkle bento tile fill, darkened for dark obsidian mode.
  static Color pastelPeriwinkle(BuildContext context) =>
      isDark(context) ? const Color(0xFF26234B) : const Color(0xFFDFDCFF);

  /// Soft blush/rose bento tile fill, darkened for dark obsidian mode.
  static Color pastelBlush(BuildContext context) =>
      isDark(context) ? const Color(0xFF3B202E) : const Color(0xFFF9DCE8);

  /// Soft mint bento tile fill, darkened for dark obsidian mode.
  static Color pastelMint(BuildContext context) =>
      isDark(context) ? const Color(0xFF17362E) : const Color(0xFFCCF2E6);

  /// Soft apricot/peach bento tile fill, darkened for dark obsidian mode.
  static Color pastelApricot(BuildContext context) =>
      isDark(context) ? const Color(0xFF3D291C) : const Color(0xFFFEE4CC);

  /// Soft sky-blue bento tile fill, darkened for dark obsidian mode.
  static Color pastelSky(BuildContext context) =>
      isDark(context) ? const Color(0xFF192F45) : const Color(0xFFDCEFFE);

  /// Accent ink color used to highlight active pills or badges on pastel surfaces.
  static Color pastelHighlightInk(BuildContext context) =>
      isDark(context) ? const Color(0xFF6366F1) : inkNavy;
}
