// ============================================================================
// mochi_settings.dart
// Purpose: Defines customization models, color/fur/theme presets, mood/action
//          enums, Riverpod persistence state, and mood-inference helpers for
//          the copilot mascot (Mochi & Atlas personas).
// Role in app: Data/model and state-management layer for the copilot feature;
//              loads/saves `MochiConfig` via `SharedPreferences`, exposes
//              `mochiConfigProvider`, and serializes config for the Web 3D JS
//              bridge via `toWebJsConfig`.
// ============================================================================

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Conversational mood state of the copilot mascot driving ambient animations.
enum MochiMood {
  /// Calm resting posture when no prompt is active.
  idle,
  /// Attentive posture while the user is typing or speaking.
  listening,
  /// Processing posture while awaiting a copilot response.
  thinking,
  /// Active speaking posture when delivering a reply.
  speaking,
  /// Upbeat celebratory mood for positive responses or greetings.
  happy,
  /// Puzzled posture when an unanswered prompt asks a question.
  confused,
  /// Attention-grabbing mood triggered by error or warning keywords.
  alert,
}

/// Discrete one-shot reaction triggers that can be fired on the mascot.
enum MochiAction {
  /// No active one-shot reaction (resting state).
  idle,
  /// Curious reaction while the user types a message.
  typingCurious,
  /// Gentle pulsing swim/orbit motion while loading.
  swimPulse,
  /// Celebratory spin on success.
  celebrateTwirl,
  /// Energetic upward hop.
  excitedHop,
  /// Friendly waving motion.
  waveTentacles,
  /// Brief startled shake on alerts or errors.
  startledShake,
  /// Playful squishy reaction when the user taps ("boops") the mascot.
  boop,
}

/// Immutable color and fur-shader preset for the fluffy Mochi persona.
class MochiPreset {
  /// Creates a named Mochi preset with ARGB colors and fur geometry parameters.
  const MochiPreset({
    required this.name,
    required this.baseColor,
    required this.tipColor,
    required this.keyColor,
    required this.furLength,
    required this.furDensity,
    required this.roughness,
    required this.specular,
    required this.clumping,
    required this.curliness,
  });

  /// Display name shown in the preset selector.
  final String name;

  /// Root/base fur color as a 32-bit `0xAARRGGBB` integer.
  final int baseColor;

  /// Outer fur tip highlight color as a 32-bit `0xAARRGGBB` integer.
  final int tipColor;

  /// Primary key-light tint color as a 32-bit `0xAARRGGBB` integer.
  final int keyColor;

  /// Strand length factor (clamped to `0.14`–`0.56` in `MochiConfig.fromJson`).
  final double furLength;

  /// Fur coverage density factor (`0.15`–`1.0`).
  final double furDensity;

  /// Surface light scattering roughness (`0.1`–`0.98`).
  final double roughness;

  /// Specular sheen strength (`0.0`–`0.85`).
  final double specular;

  /// How strongly strands group together into tufts (`0.0`–`1.0`).
  final double clumping;

  /// Curl/wave intensity along each fur strand (`0.0`–`1.0`).
  final double curliness;
}

/// Built-in catalog of curated Mochi color and fur presets.
const List<MochiPreset> kMochiPresets = [
  MochiPreset(
    name: 'Jellyfish Cloud',
    baseColor: 0xFF8EC8FA,
    tipColor: 0xFFF7FAFF,
    keyColor: 0xFFFFFFFF,
    furLength: 0.30,
    furDensity: 0.88,
    roughness: 0.72,
    specular: 0.25,
    clumping: 0.42,
    curliness: 0.22,
  ),
  MochiPreset(
    name: 'Sakura Mochi',
    baseColor: 0xFF5E2BFF,
    tipColor: 0xFFFF9EC7,
    keyColor: 0xFFFFF7ED,
    furLength: 0.31,
    furDensity: 0.75,
    roughness: 0.77,
    specular: 0.24,
    clumping: 0.35,
    curliness: 0.23,
  ),
  MochiPreset(
    name: 'Midnight Velvet',
    baseColor: 0xFF131638,
    tipColor: 0xFF67E8F9,
    keyColor: 0xFFE0F2FE,
    furLength: 0.29,
    furDensity: 0.95,
    roughness: 0.77,
    specular: 0.24,
    clumping: 0.44,
    curliness: 0.15,
  ),
  MochiPreset(
    name: 'Golden Fluff',
    baseColor: 0xFF7C3F14,
    tipColor: 0xFFFDE68A,
    keyColor: 0xFFFFFBEB,
    furLength: 0.38,
    furDensity: 0.92,
    roughness: 0.77,
    specular: 0.24,
    clumping: 0.64,
    curliness: 0.58,
  ),
  MochiPreset(
    name: 'Matcha Puff',
    baseColor: 0xFF1E4631,
    tipColor: 0xFFBBF7D0,
    keyColor: 0xFFF0FDF4,
    furLength: 0.36,
    furDensity: 0.86,
    roughness: 0.77,
    specular: 0.24,
    clumping: 0.62,
    curliness: 0.72,
  ),
  MochiPreset(
    name: 'Cyber Neon',
    baseColor: 0xFF311068,
    tipColor: 0xFFF472B6,
    keyColor: 0xFFFAE8FF,
    furLength: 0.34,
    furDensity: 0.88,
    roughness: 0.62,
    specular: 0.42,
    clumping: 0.42,
    curliness: 0.38,
  ),
  MochiPreset(
    name: 'Arctic Cloud',
    baseColor: 0xFF1D4ED8,
    tipColor: 0xFFE0F2FE,
    keyColor: 0xFFFFFFFF,
    furLength: 0.35,
    furDensity: 0.90,
    roughness: 0.82,
    specular: 0.28,
    clumping: 0.50,
    curliness: 0.44,
  ),
];

/// Selectable scene backdrop options (`id` and display `label`) for Mochi.
const List<({String id, String label})> kMochiEnvironments = [
  (id: 'transparent', label: 'Clean Glass'),
  (id: 'studio', label: 'Studio'),
  (id: 'meadow', label: 'Cloud Sky'),
  (id: 'highrise', label: 'Cozy Desk'),
  (id: 'ar', label: 'AR View'),
];

/// Immutable persisted configuration for the copilot mascot (both Mochi and Atlas personas).
class MochiConfig {
  /// Creates a mascot configuration, defaulting to the `'atlas'` persona and `'Jellyfish Cloud'` Mochi preset.
  const MochiConfig({
    this.enabled = true,
    this.useWeb3D = false,
    this.presetName = 'Jellyfish Cloud',
    this.baseColor = 0xFF8EC8FA,
    this.tipColor = 0xFFF7FAFF,
    this.keyColor = 0xFFFFFFFF,
    this.furLength = 0.30,
    this.furDensity = 0.88,
    this.curliness = 0.22,
    this.clumping = 0.42,
    this.roughness = 0.72,
    this.specular = 0.25,
    this.windStrength = 0.85,
    this.lightAngle = -74,
    this.lightIntensity = 1.35,
    this.rimIntensity = 1.35,
    this.environment = 'transparent',
    this.gpuFurEnabled = false,
    this.reactionSensitivity = 1.0,
    this.persona = 'atlas',
    this.atlasPresetName = 'Sunset Peach',
    this.atlasBodyColor = 0xFFFFEDD5,
    this.atlasGlowColor = 0xFFFB7185,
    this.atlasRingColor = 0xFFFDBA74,
    this.atlasStarColor = 0xFFFEF3C7,
    this.atlasEarStyle = 'cat',
    this.atlasAccessory = 'crown',
    this.atlasParticleStyle = 'stardust',
    this.atlasBgTheme = 'workspace',
    this.atlasScale = 1.0,
    this.atlasAnimSpeed = 1.0,
    this.atlasAutoAct = true,
    this.atlasDoubleRing = true,
  });

  /// Master toggle controlling whether the copilot mascot is shown.
  final bool enabled;

  /// Whether to render the WebView-based 3D mascot instead of native Flutter painting.
  final bool useWeb3D;

  /// Currently selected Mochi preset name (see `kMochiPresets`).
  final String presetName;

  /// Mochi inner base fur color (`0xAARRGGBB`).
  final int baseColor;

  /// Mochi outer tip fur color (`0xAARRGGBB`).
  final int tipColor;

  /// Mochi key-light tint color (`0xAARRGGBB`).
  final int keyColor;

  /// Fur strand length (`0.14`–`0.56`).
  final double furLength;

  /// Fur coverage density (`0.15`–`1.0`).
  final double furDensity;

  /// Fur strand curliness (`0.0`–`1.0`).
  final double curliness;

  /// Fur tuft clumping strength (`0.0`–`1.0`).
  final double clumping;

  /// Material surface roughness (`0.1`–`0.98`).
  final double roughness;

  /// Material specular highlight intensity (`0.0`–`0.85`).
  final double specular;

  /// Ambient breeze intensity affecting fur sway (`0.0`–`2.5`).
  final double windStrength;

  /// Key light azimuth angle in degrees (`-180.0` to `180.0`).
  final double lightAngle;

  /// Key light brightness multiplier (`0.3`–`2.5`).
  final double lightIntensity;

  /// Backlit rim-glow multiplier (`0.0`–`2.5`).
  final double rimIntensity;

  /// Selected Mochi backdrop environment ID (see `kMochiEnvironments`).
  final String environment;

  /// Enables GPU-accelerated fur rendering when supported by the Web 3D view.
  final bool gpuFurEnabled;

  /// Multiplier for how strongly the mascot reacts to chat activity (`0.4`–`2.0`).
  final double reactionSensitivity;

  /// Active mascot persona identifier: `'atlas'` or `'mochi'`.
  final String persona;

  /// Currently selected Atlas color preset name (see `kAtlasPresets`).
  final String atlasPresetName;

  /// Atlas main body color (`0xAARRGGBB`).
  final int atlasBodyColor;

  /// Atlas visor/aura glow accent color (`0xAARRGGBB`).
  final int atlasGlowColor;

  /// Atlas orbital ring color (`0xAARRGGBB`).
  final int atlasRingColor;

  /// Atlas floating accent star color (`0xAARRGGBB`).
  final int atlasStarColor;

  /// Atlas ear/headgear shape ID (see `kAtlasEarStyles`).
  final String atlasEarStyle;

  /// Atlas wearable accessory ID (see `kAtlasAccessories`).
  final String atlasAccessory;

  /// Atlas ambient particle theme ID (see `kAtlasParticleStyles`).
  final String atlasParticleStyle;

  /// Atlas backdrop theme ID (see `kAtlasBgThemes`).
  final String atlasBgTheme;

  /// Display scale multiplier for Atlas (`0.7`–`1.35`).
  final double atlasScale;

  /// Playback speed multiplier for Atlas animations (`0.5`–`2.0`).
  final double atlasAnimSpeed;

  /// Automatically triggers matching Atlas acts from chat prompts/replies when `true`.
  final bool atlasAutoAct;

  /// Displays a secondary orbital ring around Atlas when `true`.
  final bool atlasDoubleRing;

  /// Returns a copy of this `MochiConfig` with the specified fields replaced.
  MochiConfig copyWith({
    bool? enabled,
    bool? useWeb3D,
    String? presetName,
    int? baseColor,
    int? tipColor,
    int? keyColor,
    double? furLength,
    double? furDensity,
    double? curliness,
    double? clumping,
    double? roughness,
    double? specular,
    double? windStrength,
    double? lightAngle,
    double? lightIntensity,
    double? rimIntensity,
    String? environment,
    bool? gpuFurEnabled,
    double? reactionSensitivity,
    String? persona,
    String? atlasPresetName,
    int? atlasBodyColor,
    int? atlasGlowColor,
    int? atlasRingColor,
    int? atlasStarColor,
    String? atlasEarStyle,
    String? atlasAccessory,
    String? atlasParticleStyle,
    String? atlasBgTheme,
    double? atlasScale,
    double? atlasAnimSpeed,
    bool? atlasAutoAct,
    bool? atlasDoubleRing,
  }) {
    return MochiConfig(
      enabled: enabled ?? this.enabled,
      useWeb3D: useWeb3D ?? this.useWeb3D,
      presetName: presetName ?? this.presetName,
      baseColor: baseColor ?? this.baseColor,
      tipColor: tipColor ?? this.tipColor,
      keyColor: keyColor ?? this.keyColor,
      furLength: furLength ?? this.furLength,
      furDensity: furDensity ?? this.furDensity,
      curliness: curliness ?? this.curliness,
      clumping: clumping ?? this.clumping,
      roughness: roughness ?? this.roughness,
      specular: specular ?? this.specular,
      windStrength: windStrength ?? this.windStrength,
      lightAngle: lightAngle ?? this.lightAngle,
      lightIntensity: lightIntensity ?? this.lightIntensity,
      rimIntensity: rimIntensity ?? this.rimIntensity,
      environment: environment ?? this.environment,
      gpuFurEnabled: gpuFurEnabled ?? this.gpuFurEnabled,
      reactionSensitivity: reactionSensitivity ?? this.reactionSensitivity,
      persona: persona ?? this.persona,
      atlasPresetName: atlasPresetName ?? this.atlasPresetName,
      atlasBodyColor: atlasBodyColor ?? this.atlasBodyColor,
      atlasGlowColor: atlasGlowColor ?? this.atlasGlowColor,
      atlasRingColor: atlasRingColor ?? this.atlasRingColor,
      atlasStarColor: atlasStarColor ?? this.atlasStarColor,
      atlasEarStyle: atlasEarStyle ?? this.atlasEarStyle,
      atlasAccessory: atlasAccessory ?? this.atlasAccessory,
      atlasParticleStyle: atlasParticleStyle ?? this.atlasParticleStyle,
      atlasBgTheme: atlasBgTheme ?? this.atlasBgTheme,
      atlasScale: atlasScale ?? this.atlasScale,
      atlasAnimSpeed: atlasAnimSpeed ?? this.atlasAnimSpeed,
      atlasAutoAct: atlasAutoAct ?? this.atlasAutoAct,
      atlasDoubleRing: atlasDoubleRing ?? this.atlasDoubleRing,
    );
  }

  /// Converts a 32-bit ARGB integer (`0xAARRGGBB`) into a CSS `#rrggbb` hex string.
  static String toHex(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  /// Serializes all fields into a JSON map for `SharedPreferences` persistence.
  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'useWeb3D': useWeb3D,
        'presetName': presetName,
        'baseColor': baseColor,
        'tipColor': tipColor,
        'keyColor': keyColor,
        'furLength': furLength,
        'furDensity': furDensity,
        'curliness': curliness,
        'clumping': clumping,
        'roughness': roughness,
        'specular': specular,
        'windStrength': windStrength,
        'lightAngle': lightAngle,
        'lightIntensity': lightIntensity,
        'rimIntensity': rimIntensity,
        'environment': environment,
        'gpuFurEnabled': gpuFurEnabled,
        'reactionSensitivity': reactionSensitivity,
        'persona': persona,
        'atlasPresetName': atlasPresetName,
        'atlasBodyColor': atlasBodyColor,
        'atlasGlowColor': atlasGlowColor,
        'atlasRingColor': atlasRingColor,
        'atlasStarColor': atlasStarColor,
        'atlasEarStyle': atlasEarStyle,
        'atlasAccessory': atlasAccessory,
        'atlasParticleStyle': atlasParticleStyle,
        'atlasBgTheme': atlasBgTheme,
        'atlasScale': atlasScale,
        'atlasAnimSpeed': atlasAnimSpeed,
        'atlasAutoAct': atlasAutoAct,
        'atlasDoubleRing': atlasDoubleRing,
      };

  /// Builds the config payload expected by the Web 3D JavaScript renderer bridge.
  ///
  /// Converts ARGB color integers into CSS `#rrggbb` strings via `toHex` and
  /// renames `atlasDoubleRing` to the JS bridge's `'atlasRingDouble'` key.
  Map<String, dynamic> toWebJsConfig() => {
        'baseColor': toHex(baseColor),
        'tipColor': toHex(tipColor),
        'keyColor': toHex(keyColor),
        'furLength': furLength,
        'furDensity': furDensity,
        'curliness': curliness,
        'clumping': clumping,
        'roughness': roughness,
        'specular': specular,
        'windStrength': windStrength,
        'lightAngle': lightAngle,
        'lightIntensity': lightIntensity,
        'rimIntensity': rimIntensity,
        'environment': environment,
        'gpuFurEnabled': gpuFurEnabled,
        'persona': persona,
        'atlasPresetName': atlasPresetName,
        'atlasBodyColor': toHex(atlasBodyColor),
        'atlasGlowColor': toHex(atlasGlowColor),
        'atlasRingColor': toHex(atlasRingColor),
        'atlasStarColor': toHex(atlasStarColor),
        'atlasEarStyle': atlasEarStyle,
        'atlasAccessory': atlasAccessory,
        'atlasParticleStyle': atlasParticleStyle,
        'atlasBgTheme': atlasBgTheme,
        'atlasScale': atlasScale,
        'atlasAnimSpeed': atlasAnimSpeed,
        'atlasAutoAct': atlasAutoAct,
        // Note: the WebView JS renderer expects `'atlasRingDouble'` rather than `'atlasDoubleRing'`.
        'atlasRingDouble': atlasDoubleRing,
      };

  /// Reconstructs a `MochiConfig` from stored JSON, applying safe defaults and numeric clamps.
  factory MochiConfig.fromJson(Map<String, dynamic> map) {
    // Reject unknown persona identifiers and fall back to `'atlas'`.
    final rawPersona = map['persona'] as String?;
    return MochiConfig(
      enabled: map['enabled'] as bool? ?? true,
      useWeb3D: map['useWeb3D'] as bool? ?? false,
      presetName: map['presetName'] as String? ?? 'Jellyfish Cloud',
      baseColor: map['baseColor'] as int? ?? 0xFF8EC8FA,
      tipColor: map['tipColor'] as int? ?? 0xFFF7FAFF,
      keyColor: map['keyColor'] as int? ?? 0xFFFFFFFF,
      // Clamp numeric sliders so stale or manually edited storage values stay within safe bounds.
      furLength: ((map['furLength'] as num?)?.toDouble() ?? 0.30).clamp(0.14, 0.56),
      furDensity: ((map['furDensity'] as num?)?.toDouble() ?? 0.88).clamp(0.15, 1.0),
      curliness: ((map['curliness'] as num?)?.toDouble() ?? 0.22).clamp(0.0, 1.0),
      clumping: ((map['clumping'] as num?)?.toDouble() ?? 0.42).clamp(0.0, 1.0),
      roughness: ((map['roughness'] as num?)?.toDouble() ?? 0.72).clamp(0.1, 0.98),
      specular: ((map['specular'] as num?)?.toDouble() ?? 0.25).clamp(0.0, 0.85),
      windStrength: ((map['windStrength'] as num?)?.toDouble() ?? 0.85).clamp(0.0, 2.5),
      lightAngle: ((map['lightAngle'] as num?)?.toDouble() ?? -74).clamp(-180.0, 180.0),
      lightIntensity: ((map['lightIntensity'] as num?)?.toDouble() ?? 1.35).clamp(0.3, 2.5),
      rimIntensity: ((map['rimIntensity'] as num?)?.toDouble() ?? 1.35).clamp(0.0, 2.5),
      environment: map['environment'] as String? ?? 'transparent',
      gpuFurEnabled: map['gpuFurEnabled'] as bool? ?? false,
      reactionSensitivity: ((map['reactionSensitivity'] as num?)?.toDouble() ?? 1.0).clamp(0.4, 2.0),
      persona: (rawPersona == 'mochi' || rawPersona == 'atlas') ? rawPersona! : 'atlas',
      atlasPresetName: map['atlasPresetName'] as String? ?? 'Sunset Peach',
      atlasBodyColor: map['atlasBodyColor'] as int? ?? 0xFFFFEDD5,
      atlasGlowColor: map['atlasGlowColor'] as int? ?? 0xFFFB7185,
      atlasRingColor: map['atlasRingColor'] as int? ?? 0xFFFDBA74,
      atlasStarColor: map['atlasStarColor'] as int? ?? 0xFFFEF3C7,
      atlasEarStyle: map['atlasEarStyle'] as String? ?? 'cat',
      atlasAccessory: map['atlasAccessory'] as String? ?? 'crown',
      atlasParticleStyle: map['atlasParticleStyle'] as String? ?? 'stardust',
      atlasBgTheme: map['atlasBgTheme'] as String? ?? 'workspace',
      atlasScale: ((map['atlasScale'] as num?)?.toDouble() ?? 1.0).clamp(0.7, 1.35),
      atlasAnimSpeed: ((map['atlasAnimSpeed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0),
      atlasAutoAct: map['atlasAutoAct'] as bool? ?? true,
      atlasDoubleRing: map['atlasDoubleRing'] as bool? ?? true,
    );
  }
}

/// Riverpod `StateNotifier` that holds `MochiConfig` and syncs updates to `SharedPreferences`.
class MochiConfigNotifier extends StateNotifier<MochiConfig> {
  // Versioned storage key for serialized mascot customization JSON.
  static const _storageKey = 'northstar_mochi_settings_v3';

  /// Initializes with compile-time defaults, then asynchronously loads saved settings.
  MochiConfigNotifier() : super(const MochiConfig()) {
    _hydrate();
  }

  // Reads and decodes any previously saved config from local preferences.
  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        state = MochiConfig.fromJson(decoded);
      }
    } catch (_) {
      // Keep default preset if storage read fails
    }
  }

  // Updates in-memory Riverpod state immediately, then saves JSON to disk.
  Future<void> _persist(MochiConfig next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Non-fatal persistence error
    }
  }

  /// Applies an arbitrary state transformation via `updater` and persists the result.
  void update(MochiConfig Function(MochiConfig current) updater) {
    final next = updater(state);
    _persist(next);
  }

  /// Applies all colors and fur parameters from a `MochiPreset` and persists them.
  void applyPreset(MochiPreset preset) {
    _persist(
      state.copyWith(
        presetName: preset.name,
        baseColor: preset.baseColor,
        tipColor: preset.tipColor,
        keyColor: preset.keyColor,
        furLength: preset.furLength,
        furDensity: preset.furDensity,
        roughness: preset.roughness,
        specular: preset.specular,
        clumping: preset.clumping,
        curliness: preset.curliness,
      ),
    );
  }

  /// Applies the color palette from an `AtlasPreset` and persists the updated config.
  void applyAtlasPreset(AtlasPreset preset) {
    _persist(
      state.copyWith(
        atlasPresetName: preset.name,
        atlasBodyColor: preset.bodyColor,
        atlasGlowColor: preset.glowColor,
        atlasRingColor: preset.ringColor,
        atlasStarColor: preset.starColor,
      ),
    );
  }

  /// Restores all mascot settings back to `const MochiConfig()` defaults and persists them.
  void reset() {
    _persist(const MochiConfig());
  }
}

/// Global Riverpod provider exposing `MochiConfig` state and `MochiConfigNotifier` actions.
final mochiConfigProvider =
    StateNotifierProvider<MochiConfigNotifier, MochiConfig>(
  (ref) => MochiConfigNotifier(),
);

/// Immutable color palette preset for the Atlas mascot persona.
class AtlasPreset {
  /// Creates a named Atlas palette preset with 32-bit ARGB color integers.
  const AtlasPreset({
    required this.name,
    required this.bodyColor,
    required this.glowColor,
    required this.ringColor,
    required this.starColor,
  });

  /// Display name shown in the Atlas theme selector.
  final String name;

  /// Main body tint (`0xAARRGGBB`).
  final int bodyColor;

  /// Visor and glow accent color (`0xAARRGGBB`).
  final int glowColor;

  /// Orbital ring color (`0xAARRGGBB`).
  final int ringColor;

  /// Accent star color (`0xAARRGGBB`).
  final int starColor;
}

/// Built-in catalog of 8 color presets for the Atlas persona.
const List<AtlasPreset> kAtlasPresets = [
  AtlasPreset(
    name: 'Sunset Peach',
    bodyColor: 0xFFFFEDD5,
    glowColor: 0xFFFB7185,
    ringColor: 0xFFFDBA74,
    starColor: 0xFFFEF3C7,
  ),
  AtlasPreset(
    name: 'Classic Lavender',
    bodyColor: 0xFFF3E8FF,
    glowColor: 0xFFA855F7,
    ringColor: 0xFFE9D5FF,
    starColor: 0xFFFFFFFF,
  ),
  AtlasPreset(
    name: 'Sakura Blush',
    bodyColor: 0xFFFFE4EF,
    glowColor: 0xFFF472B6,
    ringColor: 0xFFFBCFE8,
    starColor: 0xFFFFF1F2,
  ),
  AtlasPreset(
    name: 'Cyber Neon',
    bodyColor: 0xFFE0FAFF,
    glowColor: 0xFF06B6D4,
    ringColor: 0xFF67E8F9,
    starColor: 0xFFA5F3FC,
  ),
  AtlasPreset(
    name: 'Golden Starlight',
    bodyColor: 0xFFFEF9C3,
    glowColor: 0xFFF59E0B,
    ringColor: 0xFFFDE047,
    starColor: 0xFFFFFFFF,
  ),
  AtlasPreset(
    name: 'Holographic Pearl',
    bodyColor: 0xFFF8FAFC,
    glowColor: 0xFF818CF8,
    ringColor: 0xFFF0ABFC,
    starColor: 0xFFE0F2FE,
  ),
  AtlasPreset(
    name: 'Matcha Mint',
    bodyColor: 0xFFDCFCE7,
    glowColor: 0xFF10B981,
    ringColor: 0xFF6EE7B7,
    starColor: 0xFFECFDF5,
  ),
  AtlasPreset(
    name: 'Midnight Obsidian',
    bodyColor: 0xFF272438,
    glowColor: 0xFF8B5CF6,
    ringColor: 0xFFC084FC,
    starColor: 0xFFF5D0FE,
  ),
];

/// Selectable ear/headgear shapes (`id` and display `label`) for Atlas.
const List<({String id, String label})> kAtlasEarStyles = [
  (id: 'cat', label: '🐱 Cat Ears'),
  (id: 'bunny', label: '🐰 Bunny'),
  (id: 'bear', label: '🐻 Bear Puffs'),
  (id: 'halo', label: '😇 Angel Halo'),
  (id: 'horns', label: '😈 Devil Horns'),
  (id: 'antenna', label: '📡 Sci-Fi Antenna'),
];

/// Selectable wearable accessories (`id` and display `label`) for Atlas.
const List<({String id, String label})> kAtlasAccessories = [
  (id: 'none', label: 'None'),
  (id: 'crown', label: '👑 Royal Crown'),
  (id: 'shades', label: '🕶️ Cool Shades'),
  (id: 'wizard', label: '🧙 Wizard Hat'),
  (id: 'headphones', label: '🎧 Studio Headphones'),
  (id: 'bowtie', label: '🎀 Ribbon Bow'),
  (id: 'hairpin', label: '⭐ Star Pin'),
];

/// Selectable ambient particle styles (`id` and display `label`) for Atlas.
const List<({String id, String label})> kAtlasParticleStyles = [
  (id: 'stardust', label: '✨ Stardust'),
  (id: 'hearts', label: '💖 Hearts'),
  (id: 'cyber', label: '💠 Cyber'),
  (id: 'fireflies', label: '🌟 Fireflies'),
  (id: 'snow', label: '❄️ Snowflakes'),
];

/// Selectable scene backdrop themes (`id` and display `label`) for Atlas.
const List<({String id, String label})> kAtlasBgThemes = [
  (id: 'workspace', label: 'Transparent'),
  (id: 'cosmic', label: 'Cosmic Void'),
  (id: 'nebula', label: 'Neon Nebula'),
  (id: 'aurora', label: 'Polar Aurora'),
  (id: 'midnight', label: 'Obsidian Slate'),
  (id: 'frosted', label: 'Soft Cloud'),
];

/// Infers an appropriate `MochiMood` from the user's `prompt` and optional assistant `reply`.
///
/// Checks keywords in priority order: `alert`, `happy`, `confused` (only while
/// awaiting a reply), and finally falls back to `speaking` or `thinking`.
MochiMood inferMochiMoodFromText(String prompt, [String? reply]) {
  final combined = '$prompt ${reply ?? ''}'.toLowerCase();
  // Highest priority: errors, warnings, and attendance-below-75% alerts.
  if (RegExp(r'error|failed|unable|sorry|warning|missed|below 75|alert')
      .hasMatch(combined)) {
    return MochiMood.alert;
  }
  // Next priority: greetings, gratitude, and celebratory keywords.
  if (RegExp(r'congrats|great|awesome|ready|completed|yay|thanks|hello|\bhi\b')
      .hasMatch(combined)) {
    return MochiMood.happy;
  }
  // Only show confused state before a reply arrives when the prompt asks for clarification.
  if (reply == null &&
      RegExp(r'\?$|why|how|explain|unclear|confus').hasMatch(combined)) {
    return MochiMood.confused;
  }
  // Default conversational state: speaking when a reply is present, otherwise thinking.
  return reply != null ? MochiMood.speaking : MochiMood.thinking;
}

/// Converts a stored 32-bit `0xAARRGGBB` color integer into a Flutter `Color`.
Color mochiColor(int argb) => Color(argb);
