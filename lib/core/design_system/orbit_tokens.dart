import 'package:flutter/material.dart';

/// Northstar Orbit Design System — Centralized Brand, Light/Dark Surface,
/// Semantic, Spacing (4px base), Radius, Breakpoint, and Typography Tokens.
abstract final class OrbitColors {
  // Brand Palette
  static const Color primaryInk = Color(0xFF14172B);
  static const Color indigo = Color(0xFF6558F5);
  static const Color violet = Color(0xFF8177FF);
  static const Color blue = Color(0xFF3D7BFA);
  static const Color softViolet = Color(0xFFA394FF);
  static const Color lime = Color(0xFFD2F36B);
  static const Color coral = Color(0xFFFF8B75);

  // Light Theme Surfaces & Text
  static const Color lightBackground = Color(0xFFF5F6FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceSecondary = Color(0xFFEEF0F6);
  static const Color lightSurfaceElevated = Color(0xFFFFFFFF);
  static const Color lightTextPrimary = Color(0xFF14172B);
  static const Color lightTextSecondary = Color(0xFF74788B);
  static const Color lightTextMuted = Color(0xFF9599AB);
  static const Color lightBorder = Color(0xFFE5E7EF);

  // Dark Theme Surfaces & Text
  static const Color darkBackground = Color(0xFF0E1224);
  static const Color darkSurface = Color(0xFF171C32);
  static const Color darkSurfaceSecondary = Color(0xFF202743);
  static const Color darkSurfaceElevated = Color(0xFF252C47);
  static const Color darkTextPrimary = Color(0xFFF4F5FA);
  static const Color darkTextSecondary = Color(0xFFA0A6BE);
  static const Color darkTextMuted = Color(0xFF7B829D);
  static const Color darkBorder = Color(0xFF303752);

  // Semantic Colors
  static const Color success = Color(0xFF238A69);
  static const Color warning = Color(0xFFBC7A22);
  static const Color error = Color(0xFFD84F63);
  static const Color info = Color(0xFF3F78D8);
}

/// Strict 4px spatial rhythm scale.
abstract final class OrbitSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
}

/// Consistent border radii across desktop dense UI and native mobile touch surfaces.
abstract final class OrbitRadius {
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double pill = 999;
}

/// Window-width breakpoints honoring Android portrait, tablet, and Windows Desktop sizing.
abstract final class OrbitBreakpoints {
  static const double compactMobile = 380;
  static const double mobileMax = 600;
  static const double tabletMax = 899;
  static const double desktopMin = 900;
  static const double wideDesktop = 1360;

  static bool isMobileWidth(double width) => width < desktopMin;
  static bool isDesktopWidth(double width) => width >= desktopMin;
  static bool isWideDesktopWidth(double width) => width >= wideDesktop;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktopMin;

  static bool isCompactMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width <= compactMobile;
}

/// Immutable ThemeExtension holding the active Orbit tokens for Light or Dark mode.
@immutable
class OrbitThemeTokens extends ThemeExtension<OrbitThemeTokens> {
  const OrbitThemeTokens({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceSecondary,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.primary,
    required this.primarySoft,
    required this.secondaryBlue,
    required this.limeAccent,
    required this.coralAccent,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
  });

  final bool isDark;
  final Color background;
  final Color surface;
  final Color surfaceSecondary;
  final Color surfaceElevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color border;
  final Color primary;
  final Color primarySoft;
  final Color secondaryBlue;
  final Color limeAccent;
  final Color coralAccent;
  final Color success;
  final Color warning;
  final Color error;
  final Color info;

  static const light = OrbitThemeTokens(
    isDark: false,
    background: OrbitColors.lightBackground,
    surface: OrbitColors.lightSurface,
    surfaceSecondary: OrbitColors.lightSurfaceSecondary,
    surfaceElevated: OrbitColors.lightSurfaceElevated,
    textPrimary: OrbitColors.lightTextPrimary,
    textSecondary: OrbitColors.lightTextSecondary,
    textMuted: OrbitColors.lightTextMuted,
    border: OrbitColors.lightBorder,
    primary: OrbitColors.indigo,
    primarySoft: Color(0x186558F5),
    secondaryBlue: OrbitColors.blue,
    limeAccent: OrbitColors.lime,
    coralAccent: OrbitColors.coral,
    success: OrbitColors.success,
    warning: OrbitColors.warning,
    error: OrbitColors.error,
    info: OrbitColors.info,
  );

  static const dark = OrbitThemeTokens(
    isDark: true,
    background: OrbitColors.darkBackground,
    surface: OrbitColors.darkSurface,
    surfaceSecondary: OrbitColors.darkSurfaceSecondary,
    surfaceElevated: OrbitColors.darkSurfaceElevated,
    textPrimary: OrbitColors.darkTextPrimary,
    textSecondary: OrbitColors.darkTextSecondary,
    textMuted: OrbitColors.darkTextMuted,
    border: OrbitColors.darkBorder,
    primary: OrbitColors.violet,
    primarySoft: Color(0x288177FF),
    secondaryBlue: OrbitColors.blue,
    limeAccent: OrbitColors.lime,
    coralAccent: OrbitColors.coral,
    success: OrbitColors.success,
    warning: OrbitColors.warning,
    error: OrbitColors.error,
    info: OrbitColors.info,
  );

  @override
  OrbitThemeTokens copyWith({
    bool? isDark,
    Color? background,
    Color? surface,
    Color? surfaceSecondary,
    Color? surfaceElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? border,
    Color? primary,
    Color? primarySoft,
    Color? secondaryBlue,
    Color? limeAccent,
    Color? coralAccent,
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
  }) {
    return OrbitThemeTokens(
      isDark: isDark ?? this.isDark,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSecondary: surfaceSecondary ?? this.surfaceSecondary,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      secondaryBlue: secondaryBlue ?? this.secondaryBlue,
      limeAccent: limeAccent ?? this.limeAccent,
      coralAccent: coralAccent ?? this.coralAccent,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      info: info ?? this.info,
    );
  }

  @override
  OrbitThemeTokens lerp(covariant ThemeExtension<OrbitThemeTokens>? other, double t) {
    if (other is! OrbitThemeTokens) return this;
    return t < 0.5 ? this : other;
  }
}

extension OrbitThemeContextX on BuildContext {
  OrbitThemeTokens get orbit {
    final ext = Theme.of(this).extension<OrbitThemeTokens>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? OrbitThemeTokens.dark
        : OrbitThemeTokens.light;
  }
}

/// Centralized Northstar Orbit Typography hierarchy.
abstract final class OrbitTypography {
  static TextStyle display(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.75,
        height: 1.15,
        color: color ?? context.orbit.textPrimary,
      );

  static TextStyle pageTitle(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.55,
        height: 1.2,
        color: color ?? context.orbit.textPrimary,
      );

  static TextStyle sectionTitle(BuildContext context, {Color? color}) =>
      TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.25,
        color: color ?? context.orbit.textPrimary,
      );

  static TextStyle cardTitle(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.32,
        color: color ?? context.orbit.textPrimary,
      );

  static TextStyle body(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.48,
        color: color ?? context.orbit.textPrimary,
      );

  static TextStyle bodyMedium(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: color ?? context.orbit.textPrimary,
      );

  static TextStyle secondary(BuildContext context, {Color? color}) =>
      TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.42,
        color: color ?? context.orbit.textSecondary,
      );

  static TextStyle meta(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.35,
        color: color ?? context.orbit.textMuted,
      );

  static TextStyle eyebrow(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.75,
        height: 1.2,
        color: color ?? context.orbit.textMuted,
      );

  static TextStyle figure(
    BuildContext context, {
    double size = 22,
    Color? color,
  }) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.15,
        color: color ?? context.orbit.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextStyle mono(
    BuildContext context, {
    double size = 12.5,
    Color? color,
  }) =>
      TextStyle(
        fontFamily: 'monospace',
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: color ?? context.orbit.textSecondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

/// Complete Light and Dark Material 3 themes wired to Orbit Design System tokens.
abstract final class OrbitThemeData {
  static ThemeData light() => _build(OrbitThemeTokens.light, Brightness.light);

  static ThemeData dark() => _build(OrbitThemeTokens.dark, Brightness.dark);

  static ThemeData _build(OrbitThemeTokens t, Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: t.background,
      cardColor: t.surface,
      dividerColor: t.border,
      extensions: [t],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: t.primary,
        onPrimary: Colors.white,
        primaryContainer: t.primarySoft,
        onPrimaryContainer: t.textPrimary,
        secondary: t.secondaryBlue,
        onSecondary: Colors.white,
        secondaryContainer: t.surfaceSecondary,
        onSecondaryContainer: t.textPrimary,
        tertiary: t.coralAccent,
        onTertiary: OrbitColors.primaryInk,
        error: t.error,
        onError: Colors.white,
        surface: t.surface,
        onSurface: t.textPrimary,
        onSurfaceVariant: t.textSecondary,
        outline: t.border,
        outlineVariant: t.border,
        surfaceContainerHighest: t.surfaceSecondary,
      ),
    );

    final textTheme = base.textTheme.apply(
      bodyColor: t.textPrimary,
      displayColor: t.textPrimary,
      fontFamilyFallback: const [
        'Geist',
        'Inter',
        'Segoe UI',
        'Roboto',
        'sans-serif',
      ],
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: t.surface,
        foregroundColor: t.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: t.textPrimary,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: t.border,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OrbitRadius.lg),
          side: BorderSide(color: t.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.isDark ? t.surfaceSecondary : t.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: OrbitSpacing.sm,
          vertical: OrbitSpacing.sm,
        ),
        hintStyle: TextStyle(fontSize: 13.5, color: t.textMuted),
        labelStyle: TextStyle(fontSize: 13, color: t.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(OrbitRadius.md),
          borderSide: BorderSide(color: t.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(OrbitRadius.md),
          borderSide: BorderSide(color: t.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(OrbitRadius.md),
          borderSide: BorderSide(color: t.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(OrbitRadius.md),
          borderSide: BorderSide(color: t.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(OrbitRadius.md),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.textPrimary,
          side: BorderSide(color: t.border),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(OrbitRadius.md),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.primary,
          minimumSize: const Size(0, 40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(OrbitRadius.md),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: t.surface,
        selectedColor: t.primary,
        secondarySelectedColor: t.primary,
        side: BorderSide(color: t.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OrbitRadius.pill),
        ),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: t.textPrimary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OrbitRadius.xl),
          side: BorderSide(color: t.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: t.isDark ? t.surfaceElevated : OrbitColors.primaryInk,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OrbitRadius.md),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: t.primarySoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? t.primary : t.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: active ? t.primary : t.textSecondary,
          );
        }),
      ),
    );
  }
}
