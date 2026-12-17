// ============================================================================
// obsidian_moon_toggle.dart
// Purpose: Animated 3D liquid-chrome to glowing-obsidian crescent moon switch
//   for toggling light and dark themes.
// Role in app: Shared theme switch in `shared/widgets/` connected to
//   `appThemeProvider` (or controlled via `checked`/`onChanged`) on both
//   desktop navigation bars and mobile settings/headers.
// ============================================================================

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/theme/app_theme.dart';

/// 3D Brushed Liquid-Chrome <-> Depressed Obsidian Crescent Pill Toggle
/// Matches the Obsidian Chrome Toggle Studio visual spec across Desktop & Mobile.
class ObsidianMoonToggle extends ConsumerStatefulWidget {
  /// Creates an `ObsidianMoonToggle`.
  const ObsidianMoonToggle({
    super.key,
    this.width = 76,
    this.checked,
    this.onChanged,
  });

  /// Horizontal width of the toggle; height is derived from the studio aspect ratio.
  final double width;

  /// Optional controlled value; when `null`, reads directly from `appThemeProvider`.
  final bool? checked;

  /// Optional callback when tapped; when `null`, toggles `appThemeProvider`.
  final ValueChanged<bool>? onChanged;

  /// Creates the state managing the chrome-to-obsidian transition animation.
  @override
  ConsumerState<ObsidianMoonToggle> createState() =>
      _ObsidianMoonToggleState();
}

/// State driving the spring-press and crescent glow `AnimationController`.
class _ObsidianMoonToggleState extends ConsumerState<ObsidianMoonToggle>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  bool _igniteFlash = false;

  /// Initializes the 520ms transition animation controller.
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  /// Animates smoothly whenever a controlled `checked` prop flips externally.
  @override
  void didUpdateWidget(covariant ObsidianMoonToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    final cur = widget.checked ?? ref.read(appThemeProvider).isDark;
    final prev = oldWidget.checked;
    if (prev != null && prev != cur) {
      _runTransition(cur);
    }
  }

  /// Runs or snaps the transition animation according to theme speed and
  /// accessibility reduced-motion settings.
  void _runTransition(bool toDark) {
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final speed = ref.read(appThemeProvider).speed;
    _ctrl.duration = disableAnimations
        ? Duration.zero
        : Duration(milliseconds: (420 / speed).round());
    setState(() => _igniteFlash = toDark);
    // Jump straight to target state when reduced motion is enabled.
    if (disableAnimations) {
      _ctrl.value = toDark ? 1.0 : 0.0;
      return;
    }
    if (toDark) {
      _ctrl.forward(from: 0.0);
    } else {
      _ctrl.reverse(from: 1.0);
    }
  }

  /// Disposes the underlying `AnimationController`.
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Builds the accessible gesture target and hardware-isolated `CustomPaint`.
  @override
  Widget build(BuildContext context) {
    // Watch theme configuration so accent color, speed, and dark state stay synced.
    final themeCfg = ref.watch(appThemeProvider);
    final isDark = widget.checked ?? themeCfg.isDark;

    // Snap controller progress when idle and out of sync (for example, on first build).
    if (!_ctrl.isAnimating) {
      final target = isDark ? 1.0 : 0.0;
      if ((_ctrl.value - target).abs() > 0.01) {
        _ctrl.value = target;
      }
    }

    // Choose either the full 560x360 studio stage or compact 316x176 pill bounds.
    final height = themeCfg.studioBackdrop
        ? widget.width * (360 / 560)
        : widget.width * (176 / 316);

    return Semantics(
      toggled: isDark,
      button: true,
      label: 'Toggle Dark Mode',
      child: GestureDetector(
        onTap: () {
          final next = !isDark;
          _runTransition(next);
          if (widget.onChanged != null) {
            widget.onChanged!(next);
          } else {
            ref.read(appThemeProvider.notifier).toggleDarkMode();
          }
        },
        child: RepaintBoundary(
          child: SizedBox(
            width: widget.width,
            height: height,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (_, _) => CustomPaint(
                painter: _ObsidianMoonPainter(
                  progress: _ctrl.value,
                  accent: themeCfg.accent,
                  studioBackdrop: themeCfg.studioBackdrop,
                  igniteFlash: _igniteFlash,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// CustomPainter rendering the brushed-chrome pill, obsidian socket, and glowing moon.
class _ObsidianMoonPainter extends CustomPainter {
  /// Creates an `_ObsidianMoonPainter` at a given transition `progress`.
  _ObsidianMoonPainter({
    required this.progress,
    required this.accent,
    required this.studioBackdrop,
    required this.igniteFlash,
  });

  final double progress;
  final ObsidianToggleAccent accent;
  final bool studioBackdrop;
  final bool igniteFlash;

  /// Paints the optional studio backdrop, recessed socket, pill body, and moon.
  @override
  void paint(Canvas canvas, Size size) {
    // Scale from virtual 560x360 studio coordinates (or crop tightly to pill).
    final double sx;
    final double sy;
    if (studioBackdrop) {
      sx = size.width / 560.0;
      sy = size.height / 360.0;
      canvas.save();
      canvas.scale(sx, sy);
    } else {
      sx = size.width / 316.0;
      sy = size.height / 176.0;
      canvas.save();
      canvas.scale(sx, sy);
      canvas.translate(-122.0, -92.0);
    }

    final glowColor = Color(accent.glow.toARGB32() | 0xFF000000);

    // Optional studio stage card crossfading between brushed silver and dark obsidian.
    if (studioBackdrop) {
      final bgRect = const Rect.fromLTWH(0, 0, 560, 360);
      final lightBg = Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.36, -0.5),
          radius: 1.3,
          colors: [Color(0xFFC8CBD4), Color(0xFF9397A4), Color(0xFF585C69)],
        ).createShader(bgRect);
      final darkBg = Paint()
        ..shader = const RadialGradient(
          center: Alignment.center,
          radius: 1.1,
          colors: [Color(0xFF141822), Color(0xFF0A0C11), Color(0xFF050609)],
        ).createShader(bgRect);

      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(32)),
        lightBg..color = Colors.white.withValues(alpha: 1.0 - progress),
      );
      if (progress > 0.01) {
        canvas.saveLayer(
          bgRect,
          Paint()..color = Colors.white.withValues(alpha: progress),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, const Radius.circular(32)),
          darkBg,
        );
        canvas.restore();
      }
    }

    // Recessed socket in Dark / ON state
    if (progress > 0.01) {
      final socketRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(145, 111, 270, 138),
        const Radius.circular(69),
      );
      canvas.drawRRect(
        socketRect,
        Paint()..color = const Color(0xFF030407).withValues(alpha: progress),
      );
      canvas.drawRRect(
        socketRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..color = const Color(0xFF2B3244).withValues(alpha: progress * 0.9),
      );
    }

    // Drop shadow in Light / OFF state
    if (progress < 0.98) {
      final shadowAlpha = (1.0 - progress) * 0.42;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(142, 136, 256, 124),
          const Radius.circular(62),
        ),
        Paint()
          ..color = const Color(0xFF05060A).withValues(alpha: shadowAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    }

    // Pill spring press transform
    final scale = 1.0 - (0.038 * progress);
    final dy = 2.0 * progress;
    canvas.translate(280, 180 + dy);
    canvas.scale(scale);
    canvas.translate(-280, -180);

    final pillRect = const Rect.fromLTWH(152, 118, 256, 124);
    final pillRRect = RRect.fromRectAndRadius(pillRect, const Radius.circular(62));

    // Brushed Chrome Body (interpolated smoothly to Obsidian body)
    final bodyColors = [
      Color.lerp(const Color(0xFFE3E6EE), const Color(0xFF1E222D), progress)!,
      Color.lerp(const Color(0xFFC5C9D5), const Color(0xFF11141C), progress)!,
      Color.lerp(const Color(0xFF848998), const Color(0xFF090B0F), progress)!,
    ];
    canvas.drawRRect(
      pillRRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bodyColors,
        ).createShader(pillRect),
    );

    // Diagonal sapphire softbox plane clipped inside pill
    canvas.save();
    canvas.clipRRect(pillRRect);
    final glassPath = Path()
      ..moveTo(145, 112)
      ..lineTo(326, 112)
      ..lineTo(214, 248)
      ..lineTo(145, 248)
      ..close();
    canvas.drawPath(
      glassPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.28 * (1.0 - progress) + 0.06 * progress),
    );

    // Ambient accent light pool inside dark obsidian pill
    if (progress > 0.25) {
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(280, 182), width: 184, height: 112),
        Paint()
          ..shader = RadialGradient(
            colors: [
              glowColor.withValues(alpha: 0.42 * progress),
              accent.deep.withValues(alpha: 0.12 * progress),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCenter(center: const Offset(280, 182), width: 184, height: 112),
          ),
      );
    }
    canvas.restore();

    // Rim stroke
    canvas.drawRRect(
      pillRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = Color.lerp(
          const Color(0xFFF1F5F9),
          const Color(0xFF3A4154),
          progress,
        )!,
    );

    // Dual shoulder specular blooms in Light state
    if (progress < 0.85) {
      final bloomPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: (1.0 - progress) * 0.85)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      final topLeftArc = Path()
        ..moveTo(164, 148)
        ..arcToPoint(const Offset(214, 118), radius: const Radius.circular(62))
        ..lineTo(268, 118);
      final botRightArc = Path()
        ..moveTo(302, 242)
        ..lineTo(346, 242)
        ..arcToPoint(const Offset(396, 212), radius: const Radius.circular(62), clockwise: false);
      canvas.drawPath(topLeftArc, bloomPaint);
      canvas.drawPath(botRightArc, bloomPaint);
    }

    // Exact Crescent Moon Path centered around (280, 180)
    final moonPath = Path()
      ..moveTo(276.46, 152.73)
      ..arcToPoint(
        const Offset(306.86, 185.89),
        radius: const Radius.circular(22.5),
        clockwise: false,
      )
      ..arcToPoint(
        const Offset(276.46, 152.73),
        radius: const Radius.circular(27.5),
        largeArc: true,
      )
      ..close();

    // Recessed CNC-engraved moon (Light) fading into Glowing Crescent (Dark)
    if (progress < 0.92) {
      canvas.drawPath(
        moonPath,
        Paint()
          ..color = const Color(0xFF373B47).withValues(alpha: 1.0 - progress),
      );
      canvas.drawPath(
        moonPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFFE2E8F0).withValues(alpha: (1.0 - progress) * 0.8),
      );
    }

    if (progress > 0.08) {
      // Halo glow
      canvas.drawPath(
        moonPath,
        Paint()
          ..color = glowColor.withValues(alpha: progress * 0.92)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * progress),
      );
      // Sparkle on tip during early trace ignition
      if (igniteFlash && progress > 0.15 && progress < 0.78) {
        final sp = math.sin(((progress - 0.15) / 0.63) * math.pi);
        canvas.drawCircle(
          const Offset(276.46, 152.73),
          10 * sp,
          Paint()
            ..color = glowColor.withValues(alpha: sp * 0.9)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      // Crisp frosted glowing crescent fill
      canvas.drawPath(
        moonPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: progress),
              Color.lerp(Colors.white, glowColor, 0.35)!.withValues(alpha: progress),
            ],
          ).createShader(const Rect.fromLTWH(250, 150, 62, 62)),
      );
    }

    canvas.restore();
  }

  /// Repaints whenever animation progress, accent color, or backdrop mode changes.
  @override
  bool shouldRepaint(covariant _ObsidianMoonPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accent != accent ||
      oldDelegate.studioBackdrop != studioBackdrop;
}
