import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import '../../../copilot/data/models/mochi_settings.dart';
import '../../../copilot/presentation/widgets/mochi_avatar_widget.dart';

class MochiSettingsScreen extends ConsumerWidget {
  const MochiSettingsScreen({super.key});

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

  Future<void> _pickColorDialog(
    BuildContext context,
    String title,
    int currentArgb,
    ValueChanged<int> onPick,
  ) async {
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(mochiConfigProvider);
    final notifier = ref.read(mochiConfigProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Mochi AI & Appearance',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.surface,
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
          // Live Preview Card
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFF3E8FF), Color(0xFFFFF1F2)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white),
            ),
            child: Column(
              children: [
                MochiAvatarWidget(
                  size: 180,
                  mood: MochiMood.happy,
                  allowWeb3D: config.useWeb3D,
                ),
                const SizedBox(height: 8),
                Text(
                  '${config.presetName} · Drag to pet or tap to boop',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Engine toggles
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppColors.border),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Show Mochi AI Avatar', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Display interactive furry companion in AI Copilot', style: TextStyle(fontSize: 12)),
                  value: config.enabled,
                  onChanged: (v) => notifier.update((c) => c.copyWith(enabled: v)),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('3D WebGL Engine on Mobile', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('Streams full 3D fur shader on Android/iOS (Windows uses native painter)', style: TextStyle(fontSize: 12)),
                  value: config.useWeb3D,
                  onChanged: (v) => notifier.update((c) => c.copyWith(useWeb3D: v)),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('GPU Physics Simulation', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text('High-detail fur strand physics vs battery-saver eco mode', style: TextStyle(fontSize: 12)),
                  value: config.gpuFurEnabled,
                  onChanged: (v) => notifier.update((c) => c.copyWith(gpuFurEnabled: v)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          const Text(
            'COAT PRESETS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.8),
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

          const SizedBox(height: 16),
          const Text(
            'HAIR & LIGHTING COLORS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.8),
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

          const SizedBox(height: 16),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'GROOMING, SHADING & LIGHTING',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.8),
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

class _ColorTile extends StatelessWidget {
  const _ColorTile({
    required this.label,
    required this.argb,
    required this.onTap,
  });

  final String label;
  final int argb;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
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
                  Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  Text(
                    MochiConfig.toHex(argb).toUpperCase(),
                    style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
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

class _SliderTile extends StatelessWidget {
  const _SliderTile({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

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
