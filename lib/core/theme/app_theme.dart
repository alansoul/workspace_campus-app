// ============================================================================
// app_theme.dart
// Purpose: Theme configuration model, accent presets, and persistent Riverpod
//          notifier managing dark mode, studio backdrop, and motion speed.
// Role in app: Exposed via `appThemeProvider` (`StateNotifierProvider`) and read
//              by the root app/theme widgets and appearance settings controls.
// ============================================================================

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Selectable accent glow presets used by the dark obsidian toggle and UI accents.
enum ObsidianToggleAccent {
  ice('Ice Blue', Color(0xFF6ECBFF), Color(0xFF38BDF8), Color(0xFF5EEAD4)),
  cyan('Northstar Cyan', Color(0xFF38F2FF), Color(0xFF06B6D4), Color(0xFFA5F3FC)),
  amethyst('Amethyst', Color(0xFFC084FC), Color(0xFF9333EA), Color(0xFFF0ABFC)),
  gold('Solar Gold', Color(0xFFFBBF24), Color(0xFFD97706), Color(0xFFFEF08A)),
  emerald('Emerald', Color(0xFF34D399), Color(0xFF059669), Color(0xFF5EEAD4));

  /// Associates a display `label` and `glow`/`deep`/`flash` palette colors with each preset.
  const ObsidianToggleAccent(this.label, this.glow, this.deep, this.flash);

  /// Human-readable preset name shown in theme settings.
  final String label;

  /// Primary luminous highlight color.
  final Color glow;

  /// Deeper saturated companion shade.
  final Color deep;

  /// Bright flash accent color for transitions.
  final Color flash;
}

/// Immutable snapshot of user-customizable theme preferences.
class AppThemeConfig {
  /// Creates a theme configuration defaulting to light mode, Ice Blue accent, and 1.0x speed.
  const AppThemeConfig({
    this.isDark = false,
    this.accent = ObsidianToggleAccent.ice,
    this.studioBackdrop = false,
    this.speed = 1.0,
  });

  /// Whether dark obsidian mode is enabled.
  final bool isDark;

  /// Selected `ObsidianToggleAccent` highlight preset.
  final ObsidianToggleAccent accent;

  /// Whether the textured/styled studio backdrop effect is enabled.
  final bool studioBackdrop;

  /// Multiplier for theme/toggle animation playback speed (clamped to `0.5`..`2.0`).
  final double speed;

  /// Returns a copy of this config with only the specified fields overridden.
  AppThemeConfig copyWith({
    bool? isDark,
    ObsidianToggleAccent? accent,
    bool? studioBackdrop,
    double? speed,
  }) {
    return AppThemeConfig(
      isDark: isDark ?? this.isDark,
      accent: accent ?? this.accent,
      studioBackdrop: studioBackdrop ?? this.studioBackdrop,
      speed: speed ?? this.speed,
    );
  }

  /// Serializes theme settings to a JSON map for `SharedPreferences` storage.
  Map<String, dynamic> toJson() => {
        'isDark': isDark,
        'accent': accent.name,
        'studioBackdrop': studioBackdrop,
        'speed': speed,
      };

  /// Rebuilds `AppThemeConfig` from JSON, falling back cleanly on missing or invalid values.
  factory AppThemeConfig.fromJson(Map<String, dynamic> json) {
    final accName = json['accent'] as String?;
    // Fall back to `ice` if a previously stored enum name no longer exists.
    final parsedAccent = ObsidianToggleAccent.values.firstWhere(
      (e) => e.name == accName,
      orElse: () => ObsidianToggleAccent.ice,
    );
    final rawSpeed = (json['speed'] as num?)?.toDouble() ?? 1.0;
    return AppThemeConfig(
      isDark: (json['isDark'] as bool?) ?? false,
      accent: parsedAccent,
      studioBackdrop: (json['studioBackdrop'] as bool?) ?? false,
      // Keep animation speed within safe 0.5x–2.0x bounds.
      speed: rawSpeed.clamp(0.5, 2.0),
    );
  }
}

/// Riverpod `StateNotifier` that hydrates, updates, and persists `AppThemeConfig`.
class AppThemeNotifier extends StateNotifier<AppThemeConfig> {
  static const _storageKey = 'northstar_theme_settings_v1';

  /// Initializes with default light config and loads saved settings from disk.
  AppThemeNotifier() : super(const AppThemeConfig()) {
    _hydrate();
  }

  /// Loads persisted theme settings from `SharedPreferences` if available.
  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        state = AppThemeConfig.fromJson(decoded);
      }
    } catch (_) {
      // Keep default light theme on test bindings
    }
  }

  /// Optimistically applies `next` state immediately and writes it to `SharedPreferences`.
  Future<void> _persist(AppThemeConfig next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Ignore persistence errors
    }
  }

  /// Flips between light and dark mode while preserving other theme settings.
  void toggleDarkMode() => _persist(state.copyWith(isDark: !state.isDark));

  /// Applies a custom transform `fn` to the current `AppThemeConfig` and persists it.
  void update(AppThemeConfig Function(AppThemeConfig current) fn) {
    _persist(fn(state));
  }

  /// Restores default theme settings and persists the reset state.
  void reset() => _persist(const AppThemeConfig());
}

/// Global Riverpod provider exposing `AppThemeNotifier` and the active `AppThemeConfig`.
final appThemeProvider =
    StateNotifierProvider<AppThemeNotifier, AppThemeConfig>(
  (ref) => AppThemeNotifier(),
);
