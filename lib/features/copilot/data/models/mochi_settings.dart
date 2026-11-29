import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum MochiMood {
  idle,
  listening,
  thinking,
  speaking,
  happy,
  confused,
  alert,
}

enum MochiAction {
  idle,
  typingCurious,
  swimPulse,
  celebrateTwirl,
  excitedHop,
  waveTentacles,
  startledShake,
  boop,
}

class MochiPreset {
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

  final String name;
  final int baseColor;
  final int tipColor;
  final int keyColor;
  final double furLength;
  final double furDensity;
  final double roughness;
  final double specular;
  final double clumping;
  final double curliness;
}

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

const List<({String id, String label})> kMochiEnvironments = [
  (id: 'transparent', label: 'Clean Glass'),
  (id: 'studio', label: 'Studio'),
  (id: 'meadow', label: 'Cloud Sky'),
  (id: 'highrise', label: 'Cozy Desk'),
  (id: 'ar', label: 'AR View'),
];

class MochiConfig {
  const MochiConfig({
    this.enabled = true,
    this.useWeb3D = true,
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
  });

  final bool enabled;
  final bool useWeb3D;
  final String presetName;
  final int baseColor;
  final int tipColor;
  final int keyColor;
  final double furLength;
  final double furDensity;
  final double curliness;
  final double clumping;
  final double roughness;
  final double specular;
  final double windStrength;
  final double lightAngle;
  final double lightIntensity;
  final double rimIntensity;
  final String environment;
  final bool gpuFurEnabled;
  final double reactionSensitivity;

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
    );
  }

  static String toHex(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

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
      };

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
      };

  factory MochiConfig.fromJson(Map<String, dynamic> map) {
    return MochiConfig(
      enabled: map['enabled'] as bool? ?? true,
      useWeb3D: map['useWeb3D'] as bool? ?? true,
      presetName: map['presetName'] as String? ?? 'Sakura Mochi',
      baseColor: map['baseColor'] as int? ?? 0xFF5E2BFF,
      tipColor: map['tipColor'] as int? ?? 0xFFFF9EC7,
      keyColor: map['keyColor'] as int? ?? 0xFFFFF7ED,
      furLength: ((map['furLength'] as num?)?.toDouble() ?? 0.31).clamp(0.14, 0.56),
      furDensity: ((map['furDensity'] as num?)?.toDouble() ?? 0.75).clamp(0.15, 1.0),
      curliness: ((map['curliness'] as num?)?.toDouble() ?? 0.23).clamp(0.0, 1.0),
      clumping: ((map['clumping'] as num?)?.toDouble() ?? 0.35).clamp(0.0, 1.0),
      roughness: ((map['roughness'] as num?)?.toDouble() ?? 0.77).clamp(0.1, 0.98),
      specular: ((map['specular'] as num?)?.toDouble() ?? 0.24).clamp(0.0, 0.85),
      windStrength: ((map['windStrength'] as num?)?.toDouble() ?? 0.85).clamp(0.0, 2.5),
      lightAngle: ((map['lightAngle'] as num?)?.toDouble() ?? -74).clamp(-180.0, 180.0),
      lightIntensity: ((map['lightIntensity'] as num?)?.toDouble() ?? 1.35).clamp(0.3, 2.5),
      rimIntensity: ((map['rimIntensity'] as num?)?.toDouble() ?? 1.35).clamp(0.0, 2.5),
      environment: map['environment'] as String? ?? 'transparent',
      gpuFurEnabled: map['gpuFurEnabled'] as bool? ?? true,
      reactionSensitivity: ((map['reactionSensitivity'] as num?)?.toDouble() ?? 1.0).clamp(0.4, 2.0),
    );
  }
}

class MochiConfigNotifier extends StateNotifier<MochiConfig> {
  static const _storageKey = 'northstar_mochi_settings_v2';

  MochiConfigNotifier() : super(const MochiConfig()) {
    _hydrate();
  }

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

  Future<void> _persist(MochiConfig next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Non-fatal persistence error
    }
  }

  void update(MochiConfig Function(MochiConfig current) updater) {
    final next = updater(state);
    _persist(next);
  }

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

  void reset() {
    _persist(const MochiConfig());
  }
}

final mochiConfigProvider =
    StateNotifierProvider<MochiConfigNotifier, MochiConfig>(
  (ref) => MochiConfigNotifier(),
);

MochiMood inferMochiMoodFromText(String prompt, [String? reply]) {
  final combined = '$prompt ${reply ?? ''}'.toLowerCase();
  if (RegExp(r'error|failed|unable|sorry|warning|missed|below 75|alert')
      .hasMatch(combined)) {
    return MochiMood.alert;
  }
  if (RegExp(r'congrats|great|awesome|ready|completed|yay|thanks|hello|\bhi\b')
      .hasMatch(combined)) {
    return MochiMood.happy;
  }
  if (reply == null &&
      RegExp(r'\?$|why|how|explain|unclear|confus').hasMatch(combined)) {
    return MochiMood.confused;
  }
  return reply != null ? MochiMood.speaking : MochiMood.thinking;
}

Color mochiColor(int argb) => Color(argb);
