import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF0B57D0);
  static const Color primaryDeep = Color(0xFF1E40AF);
  static const Color primaryContainer = Color(0xFFEFF6FF);
  static const Color accentIndigo = Color(0xFF4F46E5);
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

  // Fluid Pastel Mesh Colors
  static const Color auroraPink = Color(0xFFFDE7F3);
  static const Color auroraLavender = Color(0xFFEEF2FF);
  static const Color auroraSky = Color(0xFFE0F2FE);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bg(BuildContext context) =>
      isDark(context) ? darkBackground : const Color(0xFFF5F7FB);

  static Color card(BuildContext context) =>
      isDark(context) ? darkSurface : Colors.white;

  static Color cardBorder(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color textMain(BuildContext context) =>
      isDark(context) ? darkTextPrimary : textPrimary;

  static Color textMuted(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textSecondary;
}
