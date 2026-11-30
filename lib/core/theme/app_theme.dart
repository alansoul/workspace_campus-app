import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ObsidianToggleAccent {
  ice('Ice Blue', Color(0xFF6ECBFF), Color(0xFF38BDF8), Color(0xFF5EEAD4)),
  cyan('Northstar Cyan', Color(0xFF38F2FF), Color(0xFF06B6D4), Color(0xFFA5F3FC)),
  amethyst('Amethyst', Color(0xFFC084FC), Color(0xFF9333EA), Color(0xFFF0ABFC)),
  gold('Solar Gold', Color(0xFFFBBF24), Color(0xFFD97706), Color(0xFFFEF08A)),
  emerald('Emerald', Color(0xFF34D399), Color(0xFF059669), Color(0xFF5EEAD4));

  const ObsidianToggleAccent(this.label, this.glow, this.deep, this.flash);
  final String label;
  final Color glow;
  final Color deep;
  final Color flash;
}

class AppThemeConfig {
  const AppThemeConfig({
    this.isDark = false,
    this.accent = ObsidianToggleAccent.ice,
    this.studioBackdrop = false,
    this.speed = 1.0,
  });

  final bool isDark;
  final ObsidianToggleAccent accent;
  final bool studioBackdrop;
  final double speed;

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

  Map<String, dynamic> toJson() => {
        'isDark': isDark,
        'accent': accent.name,
        'studioBackdrop': studioBackdrop,
        'speed': speed,
      };

  factory AppThemeConfig.fromJson(Map<String, dynamic> json) {
    final accName = json['accent'] as String?;
    final parsedAccent = ObsidianToggleAccent.values.firstWhere(
      (e) => e.name == accName,
      orElse: () => ObsidianToggleAccent.ice,
    );
    final rawSpeed = (json['speed'] as num?)?.toDouble() ?? 1.0;
    return AppThemeConfig(
      isDark: (json['isDark'] as bool?) ?? false,
      accent: parsedAccent,
      studioBackdrop: (json['studioBackdrop'] as bool?) ?? false,
      speed: rawSpeed.clamp(0.5, 2.0),
    );
  }
}

class AppThemeNotifier extends StateNotifier<AppThemeConfig> {
  static const _storageKey = 'northstar_theme_settings_v1';

  AppThemeNotifier() : super(const AppThemeConfig()) {
    _hydrate();
  }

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

  Future<void> _persist(AppThemeConfig next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Ignore persistence errors
    }
  }

  void toggleDarkMode() => _persist(state.copyWith(isDark: !state.isDark));

  void update(AppThemeConfig Function(AppThemeConfig current) fn) {
    _persist(fn(state));
  }

  void reset() => _persist(const AppThemeConfig());
}

final appThemeProvider =
    StateNotifierProvider<AppThemeNotifier, AppThemeConfig>(
  (ref) => AppThemeNotifier(),
);
