// ============================================================================
// mochi_settings_screen.dart
// Purpose: Settings screen for customizing the Mochi/Atlas AI companion avatar,
//   app theme (Obsidian Dark vs Studio Light), and linked sign-in accounts.
// Role in app: Pushed from settings/navigation; watches and updates
//   `mochiConfigProvider` and `appThemeProvider` via Riverpod, and embeds
//   `AccountLinkingCard` for university/Gmail account management.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import 'package:campus_mobile/core/theme/app_theme.dart';
import 'package:campus_mobile/shared/widgets/obsidian_moon_toggle.dart';
import '../../../copilot/data/models/mochi_settings.dart';
import '../../../copilot/presentation/widgets/mochi_avatar_widget.dart';
import '../widgets/account_linking_card.dart';

/// Full-screen settings studio for configuring the AI companion and app theme.
///
/// Uses Riverpod (`mochiConfigProvider` and `appThemeProvider`) so every preset,
/// color, slider, and theme switch updates the live preview immediately.
class MochiSettingsScreen extends ConsumerWidget {
  /// Creates the Mochi AI & Appearance settings screen.
  const MochiSettingsScreen({super.key});

  /// Curated ARGB color swatches shown as quick-pick circles in `_pickColorDialog`.
  static const List<int> _paletteSwatches = [
    0xFF5E2BFF,
    0xFFFF9EC7,
    0xFF7C3F14,
    0xFFFDE68A,
    0xFF131638,
    0xFF67E8F9,
    0xFF1E4631,
    0xFFBBF7D0,
    0xFFF472B6,
    0xFF1D4ED8,
    0xFFE0F2FE,
    0xFFFFF7ED,
  ];

  /// Opens a modal dialog with preset color swatches and a 6-digit hex input
  /// so the user can customize a fur or lighting color (`currentArgb`).
  Future<void> _pickColorDialog(
    BuildContext context,
    String title,
    int currentArgb,
    ValueChanged<int> onPick,
  ) async {
    // Pre-fill the hex field without the leading '#' so the user enters 6 hex characters.
    final hexController = TextEditingController(
      text: MochiConfig.toHex(currentArgb).replaceFirst('#', '').toUpperCase(),
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _paletteSwatches.map((swatch) {
                final selected = swatch == currentArgb;
                return GestureDetector(
                  onTap: () {
                    onPick(swatch);
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Color(swatch),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? Colors.black : Colors.black12,
                        width: selected ? 2.5 : 1,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: hexController,
              maxLength: 6,
              decoration: const InputDecoration(
                prefixText: '#',
                labelText: 'Custom Hex Color',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              // Prepend opaque alpha ('FF') and parse as base-16; ignore malformed input.
              final raw = hexController.text.trim();
              final parsed = int.tryParse('FF$raw', radix: 16);
              if (parsed != null && raw.length == 6) {
                onPick(parsed);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  /// Builds the scrollable settings studio with a live avatar preview and controls.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Subscribe to companion config and app theme state, plus notifiers for edits.
    final config = ref.watch(mochiConfigProvider);
    final notifier = ref.read(mochiConfigProvider.notifier);
    final themeCfg = ref.watch(appThemeProvider);
    final themeNotifier = ref.read(appThemeProvider.notifier);

    // Resolve theme-aware surface and text colors from `AppColors`.
    final bg = AppColors.bg(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(
          'Mochi AI & Appearance',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textMain,
          ),
        ),
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: notifier.reset,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reset'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          // Seamless Blended Mochi Live Stage (zero inner rectangle border)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                MochiAvatarWidget(
                  size: 196,
                  mood: MochiMood.happy,
                  allowWeb3D: config.useWeb3D,
                ),
                const SizedBox(height: 8),
                Text(
                  '${config.presetName} · Drag to pet or tap to boop',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: textMuted,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // University email verification and multi-Gmail account linking card
          const AccountLinkingCard(),

          // Theme & Obsidian Chrome Toggle Studio
          Card(
            color: card,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Theme & Obsidian Chrome Toggle',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              themeCfg.isDark
                                  ? 'Obsidian Dark active across Desktop & Mobile'
                                  : 'Studio Light active across Desktop & Mobile',
                              style: TextStyle(fontSize: 12, color: textMuted),
                            ),
                          ],
                        ),
                      ),
                      const ObsidianMoonToggle(width: 112),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'TRACE ACCENT',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Render a selectable chip with a glowing color dot for each toggle accent.
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ObsidianToggleAccent.values.map((accent) {
                      final active = themeCfg.accent == accent;
                      return ChoiceChip(
                        selected: active,
                        avatar: CircleAvatar(backgroundColor: accent.glow),
                        label: Text(accent.label),
                        onSelected: (_) => themeNotifier.update(
                          (c) => c.copyWith(accent: accent),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  // Toggle between a floating transparent pill and a framed studio backdrop plate.
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Obsidian Studio Toggle Plate',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        color: textMain,
                      ),
                    ),
                    subtitle: Text(
                      'Transparent pill floats directly vs studio backdrop stage',
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                    value: themeCfg.studioBackdrop,
                    onChanged: (v) => themeNotifier.update(
                      (c) => c.copyWith(studioBackdrop: v),
                    ),
                  ),
                  // Adjust animation playback speed for the Obsidian Moon theme toggle.
                  Row(
                    children: [
                      Text(
                        'Toggle Speed (${themeCfg.speed.toStringAsFixed(1)}x)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: textMain,
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: themeCfg.speed,
                          min: 0.5,
                          max: 2.0,
                          divisions: 6,
                          onChanged: (v) => themeNotifier.update(
                            (c) => c.copyWith(speed: v),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Persona Switcher + Atlas Studio
          const SizedBox(height: 16),
          Card(
            color: card,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI COMPANION PERSONA',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: textMuted,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        selected: config.persona != 'mochi',
                        label: const Text('Atlas 3D (56+ Acts)'),
                        onSelected: (_) => notifier.update(
                          (c) => c.copyWith(persona: 'atlas'),
                        ),
                      ),
                      ChoiceChip(
                        selected: config.persona == 'mochi',
                        label: const Text('Mochi-Puff Fur'),
                        onSelected: (_) => notifier.update(
                          (c) => c.copyWith(persona: 'mochi'),
                        ),
                      ),
                    ],
                  ),
                  // Show Atlas 3D customization (themes, ears, accessories, idle acts) only when Atlas is active.
                  if (config.persona != 'mochi') ...[
                    const SizedBox(height: 12),
                    Text(
                      'ATLAS THEMES & ACCESSORIES',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: textMuted,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: kAtlasPresets.map((preset) {
                        return ChoiceChip(
                          selected: config.atlasPresetName == preset.name,
                          avatar: CircleAvatar(
                            backgroundColor: Color(preset.glowColor),
                          ),
                          label: Text(preset.name),
                          onSelected: (_) => notifier.applyAtlasPreset(preset),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: kAtlasEarStyles.map((ear) {
                        return ChoiceChip(
                          selected: config.atlasEarStyle == ear.id,
                          label: Text(ear.label),
                          onSelected: (_) => notifier.update(
                            (c) => c.copyWith(atlasEarStyle: ear.id),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: kAtlasAccessories.map((acc) {
                        return ChoiceChip(
                          selected: config.atlasAccessory == acc.id,
                          label: Text(acc.label),
                          onSelected: (_) => notifier.update(
                            (c) => c.copyWith(atlasAccessory: acc.id),
                          ),
                        );
                      }).toList(),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Living Idle Auto-Acts',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                      value: config.atlasAutoAct,
                      onChanged: (v) => notifier.update(
                        (c) => c.copyWith(atlasAutoAct: v),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Engine toggles controlling avatar visibility, mobile WebGL 3D rendering, and GPU fur physics.
          Card(
            color: card,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: border),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Show Mochi AI Avatar', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Display interactive furry companion in AI Copilot', style: TextStyle(fontSize: 12)),
                  value: config.enabled,
                  onChanged: (v) => notifier.update((c) => c.copyWith(enabled: v)),
                ),
                Divider(height: 1, color: border),
                SwitchListTile(
                  title: const Text('3D WebGL Engine on Mobile', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Streams full 3D fur shader on Android/iOS (Windows uses native painter)', style: TextStyle(fontSize: 12)),
                  value: config.useWeb3D,
                  onChanged: (v) => notifier.update((c) => c.copyWith(useWeb3D: v)),
                ),
                Divider(height: 1, color: border),
                SwitchListTile(
                  title: const Text('GPU Physics Simulation', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('High-detail fur strand physics vs battery-saver eco mode', style: TextStyle(fontSize: 12)),
                  value: config.gpuFurEnabled,
                  onChanged: (v) => notifier.update((c) => c.copyWith(gpuFurEnabled: v)),
                ),
              ],
            ),
          ),

          // Quick-apply fur coat color and grooming presets.
          const SizedBox(height: 16),
          Text(
            'COAT PRESETS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: textMuted, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kMochiPresets.map((preset) {
              final active = config.presetName == preset.name;
              return ChoiceChip(
                selected: active,
                avatar: CircleAvatar(backgroundColor: Color(preset.baseColor)),
                label: Text(preset.name),
                onSelected: (_) => notifier.applyPreset(preset),
              );
            }).toList(),
          ),

          // Background lighting and scene presets for the avatar stage.
          const SizedBox(height: 16),
          const Text(
            'ENVIRONMENT SCENE',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kMochiEnvironments.map((env) {
              return ChoiceChip(
                selected: config.environment == env.id,
                label: Text(env.label),
                onSelected: (_) => notifier.update(
                  (c) => c.copyWith(environment: env.id, presetName: c.presetName),
                ),
              );
            }).toList(),
          ),

          // Custom root fur, tip fur, and key light color pickers (marks preset as 'Custom').
          const SizedBox(height: 16),
          Text(
            'HAIR & LIGHTING COLORS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: textMuted, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ColorTile(
                  label: 'Root',
                  argb: config.baseColor,
                  onTap: () => _pickColorDialog(
                    context,
                    'Pick Root Fur Color',
                    config.baseColor,
                    (c) => notifier.update((curr) => curr.copyWith(baseColor: c, presetName: 'Custom')),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ColorTile(
                  label: 'Tip',
                  argb: config.tipColor,
                  onTap: () => _pickColorDialog(
                    context,
                    'Pick Tip Fur Color',
                    config.tipColor,
                    (c) => notifier.update((curr) => curr.copyWith(tipColor: c, presetName: 'Custom')),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ColorTile(
                  label: 'Key Light',
                  argb: config.keyColor,
                  onTap: () => _pickColorDialog(
                    context,
                    'Pick Key Light Color',
                    config.keyColor,
                    (c) => notifier.update((curr) => curr.copyWith(keyColor: c, presetName: 'Custom')),
                  ),
                ),
              ),
            ],
          ),

          // Fine-grained sliders for fur geometry, material shading, lighting, and reaction speed.
          const SizedBox(height: 16),
          Card(
            color: card,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GROOMING, SHADING & LIGHTING',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: textMuted, letterSpacing: 0.8),
                  ),
                  _SliderTile(
                    label: 'Fur Length',
                    valueLabel: '${(config.furLength * 100).round()}%',
                    value: config.furLength,
                    min: 0.14,
                    max: 0.56,
                    onChanged: (v) => notifier.update((c) => c.copyWith(furLength: v, presetName: 'Custom')),
                  ),
                  _SliderTile(
                    label: 'Fur Density',
                    valueLabel: '${(config.furDensity * 100).round()}%',
                    value: config.furDensity,
                    min: 0.15,
                    max: 1.0,
                    onChanged: (v) => notifier.update((c) => c.copyWith(furDensity: v, presetName: 'Custom')),
                  ),
                  _SliderTile(
                    label: 'Curl / Waviness',
                    valueLabel: '${(config.curliness * 100).round()}%',
                    value: config.curliness,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (v) => notifier.update((c) => c.copyWith(curliness: v, presetName: 'Custom')),
                  ),
                  _SliderTile(
                    label: 'Tuft Clumping',
                    valueLabel: '${(config.clumping * 100).round()}%',
                    value: config.clumping,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (v) => notifier.update((c) => c.copyWith(clumping: v, presetName: 'Custom')),
                  ),
                  _SliderTile(
                    label: 'Wind Breeze',
                    valueLabel: config.windStrength.toStringAsFixed(2),
                    value: config.windStrength,
                    min: 0.0,
                    max: 2.5,
                    onChanged: (v) => notifier.update((c) => c.copyWith(windStrength: v)),
                  ),
                  _SliderTile(
                    label: 'Roughness',
                    valueLabel: config.roughness.toStringAsFixed(2),
                    value: config.roughness,
                    min: 0.1,
                    max: 0.98,
                    onChanged: (v) => notifier.update((c) => c.copyWith(roughness: v, presetName: 'Custom')),
                  ),
                  _SliderTile(
                    label: 'Specular Sheen',
                    valueLabel: config.specular.toStringAsFixed(2),
                    value: config.specular,
                    min: 0.0,
                    max: 0.85,
                    onChanged: (v) => notifier.update((c) => c.copyWith(specular: v, presetName: 'Custom')),
                  ),
                  _SliderTile(
                    label: 'Light Angle',
                    valueLabel: '${config.lightAngle.round()}°',
                    value: config.lightAngle,
                    min: -180,
                    max: 180,
                    onChanged: (v) => notifier.update((c) => c.copyWith(lightAngle: v)),
                  ),
                  _SliderTile(
                    label: 'Key Intensity',
                    valueLabel: config.lightIntensity.toStringAsFixed(2),
                    value: config.lightIntensity,
                    min: 0.3,
                    max: 2.5,
                    onChanged: (v) => notifier.update((c) => c.copyWith(lightIntensity: v)),
                  ),
                  _SliderTile(
                    label: 'Rim Glow',
                    valueLabel: config.rimIntensity.toStringAsFixed(2),
                    value: config.rimIntensity,
                    min: 0.0,
                    max: 2.5,
                    onChanged: (v) => notifier.update((c) => c.copyWith(rimIntensity: v)),
                  ),
                  _SliderTile(
                    label: 'Reaction Sensitivity',
                    valueLabel: '${config.reactionSensitivity.toStringAsFixed(1)}x',
                    value: config.reactionSensitivity,
                    min: 0.4,
                    max: 2.0,
                    onChanged: (v) => notifier.update((c) => c.copyWith(reactionSensitivity: v)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tappable summary tile displaying a color circle, label, and hex code.
class _ColorTile extends StatelessWidget {
  /// Creates a color picker tile for `label` showing `argb` and calling `onTap`.
  const _ColorTile({
    required this.label,
    required this.argb,
    required this.onTap,
  });

  /// Display title for this color slot (e.g., 'Root', 'Tip').
  final String label;

  /// Current 32-bit ARGB color value.
  final int argb;

  /// Callback invoked when the user taps the tile to open the color picker dialog.
  final VoidCallback onTap;

  /// Builds the bordered tile with a swatch circle and uppercase hex code.
  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(argb),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black12),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: textMain)),
                  Text(
                    MochiConfig.toHex(argb).toUpperCase(),
                    style: TextStyle(fontSize: 10, color: textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Labeled slider row used for grooming, shading, and lighting parameters.
class _SliderTile extends StatelessWidget {
  /// Creates a slider tile clamped between `min` and `max`.
  const _SliderTile({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  /// Human-readable setting name shown on the left.
  final String label;

  /// Formatted current value shown on the right (e.g., '50%', '1.2x').
  final String valueLabel;

  /// Current numeric value for the slider.
  final double value;

  /// Minimum allowed slider value.
  final double min;

  /// Maximum allowed slider value.
  final double max;

  /// Callback fired continuously as the user drags the slider.
  final ValueChanged<double> onChanged;

  /// Builds the label/value header row above a clamped `Slider`.
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            Text(valueLabel, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
        // Clamp prevents Flutter Slider assertions if persisted config drifts outside min..max.
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
