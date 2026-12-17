// ============================================================================
// mochi_avatar_widget.dart
// Purpose: Renders the animated Mochi jellyfish AI mascot (or delegates to
//   `AtlasAvatarWidget` when another persona is selected), supporting a
//   transparent 3D WebView embed on mobile with a native `CustomPaint` fallback.
// Role in app: Used across Copilot headers, voice mode, and avatar settings;
//   watches `mochiConfigProvider` via Riverpod for live customization updates.
// ============================================================================

import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../data/models/mochi_settings.dart';
import 'atlas_avatar_widget.dart';

/// Interactive AI mascot widget that renders either Mochi or the Atlas persona.
///
/// On Android and iOS when 3D WebView mode is enabled, this stacks a live
/// `WebViewWidget` over a native `CustomPaint` jellyfish so the native avatar
/// acts as an instant placeholder and seamless fallback on WebView errors.
class MochiAvatarWidget extends ConsumerStatefulWidget {
  /// Creates a `MochiAvatarWidget` with optional mood, audio, and action triggers.
  const MochiAvatarWidget({
    super.key,
    this.size = 180,
    this.mood = MochiMood.idle,
    this.audioLevel = 0.0,
    this.boopTrigger = 0,
    this.action = MochiAction.idle,
    this.actionTrigger = 0,
    this.atlasActId,
    this.showActPill = false,
    this.allowWeb3D = true,
  });

  /// Square width and height of the avatar canvas in logical pixels.
  final double size;

  /// Current emotional/activity state (idle, thinking, speaking, happy, confused).
  final MochiMood mood;

  /// Normalized microphone or TTS amplitude (`0.0`–`1.0`) driving speaking motion.
  final double audioLevel;

  /// Monotonically incremented counter that triggers a tap/boop reaction when changed.
  final int boopTrigger;

  /// Special gesture/animation currently requested for the avatar.
  final MochiAction action;

  /// Monotonically incremented counter that triggers `action` playback when changed.
  final int actionTrigger;

  /// Optional explicit Atlas animation act ID overriding the `action` mapping.
  final String? atlasActId;

  /// Whether to show the current act label pill when delegated to `AtlasAvatarWidget`.
  final bool showActPill;

  /// Whether the 3D WebView embed may be used on supported mobile platforms.
  final bool allowWeb3D;

  /// Creates the mutable state managing animation tickers and the WebView bridge.
  @override
  ConsumerState<MochiAvatarWidget> createState() => _MochiAvatarWidgetState();
}

/// State for `MochiAvatarWidget`, coordinating the native loop and JS WebView sync.
class _MochiAvatarWidgetState extends ConsumerState<MochiAvatarWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  WebViewController? _webController;
  bool _webViewFailed = false;
  bool _webViewReady = false;
  Offset _lookOffset = Offset.zero;
  double _boopImpulse = 0.0;
  int _lastBoopTrigger = 0;
  double _actionImpulse = 0.0;
  int _lastActionTrigger = 0;

  /// Detects Flutter widget-test bindings so animations do not spin endlessly in tests.
  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  /// True only on Android/iOS builds (not web, desktop, or tests) when `allowWeb3D` is on.
  bool get _supportsMobileWebView =>
      !kIsWeb &&
      !_isTestBinding &&
      widget.allowWeb3D &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Initializes the continuous 4-second breathing/swaying animation controller.
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..addListener(() {
        // Exponentially decay the boop bounce impulse each frame.
        if (_boopImpulse > 0.001) {
          _boopImpulse *= 0.90;
        } else {
          _boopImpulse = 0.0;
        }
        // Linearly decay the active gesture/action impulse down to zero.
        if (_actionImpulse > 0.001) {
          _actionImpulse = math.max(0.0, _actionImpulse - 0.015);
        } else {
          _actionImpulse = 0.0;
        }
      });
  }

  /// Re-evaluates ticker state whenever accessibility or ticker-mode ancestors change.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  /// Starts or pauses `_controller` based on reduced-motion settings, `TickerMode`, and tests.
  void _syncTicker() {
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final shouldRun = !_isTestBinding &&
        !reducedMotion &&
        TickerMode.valuesOf(context).enabled;
    if (shouldRun) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  /// Handles external trigger counters and pushes updated mood/audio state to the WebView.
  @override
  void didUpdateWidget(covariant MochiAvatarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Trigger a boop bounce whenever the parent increments `boopTrigger`.
    if (widget.boopTrigger != _lastBoopTrigger) {
      _lastBoopTrigger = widget.boopTrigger;
      _triggerBoop();
    }
    // Start a new action envelope whenever `actionTrigger` advances for a non-idle action.
    if (widget.actionTrigger != _lastActionTrigger &&
        widget.action != MochiAction.idle) {
      _lastActionTrigger = widget.actionTrigger;
      _actionImpulse = 1.0;
    }
    // Forward live mood or voice amplitude changes to the embedded 3D WebView.
    if (widget.mood != oldWidget.mood || widget.audioLevel != oldWidget.audioLevel) {
      _syncWebState();
    }
  }

  /// Lazily initializes the mobile `WebViewController` for the `/mochi-embed` 3D scene.
  void _initWebViewIfNeeded(MochiConfig config) {
    if (_webController != null || !_supportsMobileWebView || !config.useWeb3D || _webViewFailed) {
      return;
    }

    // Pass initial fur, lighting, and environment parameters via URL query params.
    final uri = Uri.https('workspace-campus-web.vercel.app', '/mochi-embed', {
      'env': config.environment,
      'baseColor': MochiConfig.toHex(config.baseColor),
      'tipColor': MochiConfig.toHex(config.tipColor),
      'keyColor': MochiConfig.toHex(config.keyColor),
      'furLength': config.furLength.toStringAsFixed(2),
      'furDensity': config.furDensity.toStringAsFixed(2),
      'curliness': config.curliness.toStringAsFixed(2),
      'clumping': config.clumping.toStringAsFixed(2),
      'roughness': config.roughness.toStringAsFixed(2),
      'specular': config.specular.toStringAsFixed(2),
      'windStrength': config.windStrength.toStringAsFixed(2),
      'lightAngle': config.lightAngle.round().toString(),
      'lightIntensity': config.lightIntensity.toStringAsFixed(2),
      'rimIntensity': config.rimIntensity.toStringAsFixed(2),
      'gpu': config.gpuFurEnabled ? '1' : '0',
    });

    // Platform bridge: configure unrestricted JS and transparent canvas over Flutter UI.
    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            // Once the embed finishes loading, fade it in and push initial config/state.
            if (mounted) {
              setState(() => _webViewReady = true);
              _syncWebConfig(ref.read(mochiConfigProvider));
              _syncWebState();
            }
          },
          onWebResourceError: (_) {
            // Fallback: if the 3D embed fails to load (offline/blocked), stay on native painter.
            if (mounted) {
              setState(() => _webViewFailed = true);
            }
          },
        ),
      )
      ..loadRequest(uri);

    _webController = ctrl;
  }

  /// Sends updated visual customization settings to the JS `window.setMochiConfig` hook.
  void _syncWebConfig(MochiConfig config) {
    if (!_webViewReady || _webController == null) return;
    final payload = jsonEncode(config.toWebJsConfig());
    _webController!.runJavaScript(
      'if (window.setMochiConfig) window.setMochiConfig($payload);',
    );
  }

  /// Sends current `mood` and sensitivity-scaled `audioLevel` to `window.setMochiState`.
  void _syncWebState() {
    if (!_webViewReady || _webController == null) return;
    final cfg = ref.read(mochiConfigProvider);
    final payload = jsonEncode({
      'mood': widget.mood.name,
      'audioLevel': (widget.audioLevel * cfg.reactionSensitivity).clamp(0.0, 1.0),
    });
    _webController!.runJavaScript(
      'if (window.setMochiState) window.setMochiState($payload);',
    );
  }

  /// Triggers a local boop bounce and notifies the 3D WebView if ready.
  void _triggerBoop() {
    _boopImpulse = 1.0;
    if (_webViewReady && _webController != null) {
      _webController!.runJavaScript(
        'if (window.setMochiState) window.setMochiState({ boop: true });',
      );
    }
  }

  /// Disposes the underlying `AnimationController` when the widget is removed.
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Builds the appropriate persona avatar (Atlas, 3D Mochi WebView, or native Mochi).
  @override
  Widget build(BuildContext context) {
    final config = ref.watch(mochiConfigProvider);

    // Push live Riverpod config changes directly to the WebView without recreating it.
    ref.listen<MochiConfig>(mochiConfigProvider, (prev, next) {
      _syncWebConfig(next);
    });

    // Persona switch: delegate to `AtlasAvatarWidget` when the active persona is not Mochi.
    if (config.persona != 'mochi') {
      final mappedAct = (widget.atlasActId != null && widget.atlasActId!.isNotEmpty)
          ? widget.atlasActId
          : switch (widget.action) {
              MochiAction.typingCurious => 'speed_typing',
              MochiAction.swimPulse => 'hyper_loading_orbit',
              MochiAction.celebrateTwirl => 'rainbow_aura_twirl',
              MochiAction.excitedHop => 'excited_hop',
              MochiAction.waveTentacles => 'wave_bounce',
              MochiAction.startledShake => 'surprised_jump',
              MochiAction.boop => 'boop',
              MochiAction.idle => widget.boopTrigger > 0 ? 'boop' : null,
            };
      return RepaintBoundary(
        child: AtlasAvatarWidget(
          size: widget.size,
          mood: widget.mood,
          audioLevel: widget.audioLevel,
          actId: mappedAct,
          actTrigger: widget.actionTrigger + widget.boopTrigger,
          allowWeb3D: widget.allowWeb3D && config.useWeb3D,
          showActPill: widget.showActPill,
        ),
      );
    }

    // Mobile 3D WebView mode: render native painter underneath and cross-fade WebView on ready.
    if (_supportsMobileWebView && config.useWeb3D && !_webViewFailed) {
      _initWebViewIfNeeded(config);
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            children: [
              // Native fallback stays visible until the WebView finishes loading.
              _buildNativePainter(config),
              if (_webController != null)
                AnimatedOpacity(
                  opacity: _webViewReady ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 260),
                  child: WebViewWidget(controller: _webController!),
                ),
            ],
          ),
        ),
      );
    }

    // Desktop, web, reduced-3D, or WebView-error fallback: pure native CustomPaint avatar.
    return _buildNativePainter(config);
  }

  /// Builds the interactive native `CustomPaint` Mochi avatar with tap-boop and drag-look.
  Widget _buildNativePainter(MochiConfig config) {
    return GestureDetector(
      onTap: _triggerBoop,
      onPanUpdate: (details) {
        // Normalize drag coordinates into [-1, 1] so Mochi's eyes and head follow the finger.
        final norm = Offset(
          ((details.localPosition.dx / widget.size) - 0.5) * 2,
          ((details.localPosition.dy / widget.size) - 0.5) * 2,
        );
        _lookOffset = Offset(
          norm.dx.clamp(-1.0, 1.0),
          norm.dy.clamp(-1.0, 1.0),
        );
        // Trigger a manual repaint when the animation loop is paused (e.g. reduced motion).
        if (!_controller.isAnimating && mounted) {
          setState(() {});
        }
      },
      onPanEnd: (_) {
        // Smoothly snap gaze back to center when the drag ends.
        _lookOffset = Offset.zero;
        if (!_controller.isAnimating && mounted) {
          setState(() {});
        }
      },
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              size: Size.square(widget.size),
              painter: _MochiJellyfishPainter(
                config: config,
                mood: widget.mood,
                audioLevel: widget.audioLevel,
                t: _controller.value,
                lookOffset: _lookOffset,
                boopImpulse: _boopImpulse,
                action: widget.action,
                actionImpulse: _actionImpulse,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Custom 2D canvas painter that renders the animated plush Mochi jellyfish.
class _MochiJellyfishPainter extends CustomPainter {
  /// Creates a painter snapshot for the current animation tick `t` and state inputs.
  _MochiJellyfishPainter({
    required this.config,
    required this.mood,
    required this.audioLevel,
    required this.t,
    required this.lookOffset,
    required this.boopImpulse,
    required this.action,
    required this.actionImpulse,
  });

  final MochiConfig config;
  final MochiMood mood;
  final double audioLevel;
  final double t;
  final Offset lookOffset;
  final double boopImpulse;
  final MochiAction action;
  final double actionImpulse;

  /// Draws environment backdrop, shadow, tentacles, collar, dome, face, and sparkles.
  @override
  void paint(Canvas canvas, Size size) {
    // Convert normalized controller tick [0, 1) to radians and compute breathing/audio boost.
    final phase = t * 2 * math.pi;
    final sens = config.reactionSensitivity;
    final speakingBoost =
        mood == MochiMood.speaking ? (0.35 + audioLevel * 0.9) * sens : 0.0;
    final breathSpeed = mood == MochiMood.thinking ? 2.0 : 1.0;

    // Action progress (0 -> 1) and half-sine envelope used to smoothly ease special gestures.
    final aProg = 1.0 - actionImpulse.clamp(0.0, 1.0);
    final aEnv = action != MochiAction.idle && actionImpulse > 0.02
        ? math.sin(aProg * math.pi)
        : 0.0;

    // Base squash-and-stretch, vertical bob/boop bounce, and mood tilt angle.
    double sx = 1.0 - math.sin(phase * breathSpeed) * 0.025;
    double sy = 1.0 + math.sin(phase * breathSpeed) * (0.03 + speakingBoost * 0.03);
    double jumpY =
        (math.sin(phase * breathSpeed) * 3.0 + boopImpulse * -12.0) *
            (size.height / 180);
    double rot = mood == MochiMood.confused
        ? 0.10
        : mood == MochiMood.thinking
            ? -0.07
            : math.sin(phase) * 0.03;

    // Layer per-action motion modifiers on top of the baseline breathing transform.
    if (action == MochiAction.swimPulse && aEnv > 0.01) {
      final pulse = math.sin(aProg * math.pi * 2);
      sy += pulse * 0.14 * aEnv;
      sx -= pulse * 0.11 * aEnv;
      jumpY -= aEnv * (size.height * 0.08);
    } else if (action == MochiAction.celebrateTwirl && aEnv > 0.01) {
      sx *= math.cos(aProg * math.pi * 2).abs().clamp(0.28, 1.0);
      jumpY -= aEnv * (size.height * 0.10);
    } else if (action == MochiAction.excitedHop && aEnv > 0.01) {
      final bounce = math.sin(aProg * math.pi * 2).abs();
      jumpY -= bounce * (size.height * 0.11);
      rot += math.sin(aProg * math.pi * 4) * 0.10;
    } else if (action == MochiAction.typingCurious && aEnv > 0.01) {
      rot += math.sin(phase * 3) * 0.12 * aEnv;
    } else if (action == MochiAction.waveTentacles && aEnv > 0.01) {
      rot += math.sin(aProg * math.pi * 4) * 0.11 * aEnv;
    } else if (action == MochiAction.startledShake && aEnv > 0.01) {
      rot += math.sin(aProg * math.pi * 8) * 0.18 * (1.0 - aProg);
    }

    final skyBlue = Color(config.baseColor);
    final snowyCrown = Color(config.tipColor);
    final keyHighlight = Color(config.keyColor);
    final deepBlue = Color.lerp(skyBlue, const Color(0xFF3B82F6), 0.34) ?? skyBlue;

    canvas.save();

    // Only draw environment backdrop when non-transparent (seamless Blender cutout by default)
    if (config.environment == 'studio') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)),
        Paint()..color = const Color(0xFF0A0B14),
      );
    } else if (config.environment == 'meadow') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF60A5FA), Color(0xFFDBEAFE)],
          ).createShader(Offset.zero & size),
      );
    } else if (config.environment == 'highrise') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF312E81), Color(0xFFC2410C)],
          ).createShader(Offset.zero & size),
      );
    }

    final baseR = size.width * 0.33;
    final cx = size.width / 2 + lookOffset.dx * 3.5;
    final cy = size.height * 0.41 + jumpY;

    // Subtle soft ground contact shadow below tentacles
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.90),
        width: baseR * (1.45 - boopImpulse * 0.25),
        height: baseR * 0.22,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    canvas.translate(cx, cy);
    canvas.rotate(rot);
    canvas.scale(sx, sy);

    // 1. 6 Plush Tentacles hanging & swaying cleanly from underside
    final tentacleConfigs = [
      (x: -baseR * 0.52, y: baseR * 0.22, len: baseR * 0.92, curl: -baseR * 0.28, ph: 0.0),
      (x: -baseR * 0.24, y: baseR * 0.26, len: baseR * 0.88, curl: -baseR * 0.12, ph: 1.1),
      (x: -baseR * 0.02, y: baseR * 0.28, len: baseR * 1.02, curl: -baseR * 0.06, ph: 2.2),
      (x: baseR * 0.22, y: baseR * 0.26, len: baseR * 0.86, curl: baseR * 0.14, ph: 3.3),
      (x: baseR * 0.48, y: baseR * 0.22, len: baseR * 0.98, curl: baseR * 0.28, ph: 4.4),
    ];

    final waveAmp = action == MochiAction.waveTentacles
        ? baseR * 0.22
        : action == MochiAction.swimPulse
            ? baseR * 0.18
            : baseR * (0.07 + config.windStrength * 0.04);
    final waveSpd = action == MochiAction.waveTentacles ? 3.0 : 1.4;

    for (final leg in tentacleConfigs) {
      final sway = math.sin(phase * waveSpd + leg.ph) * waveAmp;
      final tipX = leg.x + leg.curl + sway;
      final tipY = leg.y + leg.len - aEnv * (baseR * 0.08);

      final path = Path()
        ..moveTo(leg.x, leg.y)
        ..quadraticBezierTo(
          leg.x + leg.curl * 0.4 + sway * 0.45,
          leg.y + leg.len * 0.55,
          tipX,
          tipY,
        );

      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [skyBlue, deepBlue],
          ).createShader(Rect.fromLTWH(-baseR, 0, baseR * 2, baseR * 1.5))
          ..style = PaintingStyle.stroke
          ..strokeWidth = baseR * 0.20
          ..strokeCap = StrokeCap.round,
      );

      // Soft plush tip bulb
      canvas.drawCircle(
        Offset(tipX, tipY),
        baseR * 0.105,
        Paint()..color = deepBlue,
      );
    }

    // 2. 7-lobe scalloped puffy sky-blue collar rim
    final collarY = baseR * 0.18;
    for (var i = -2; i <= 2; i++) {
      final lx = i * baseR * 0.36;
      final ly = collarY - (i.abs() == 2 ? baseR * 0.07 : 0.0);
      canvas.drawCircle(
        Offset(lx, ly),
        baseR * 0.34,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.2, -0.4),
            colors: [Color.lerp(skyBlue, Colors.white, 0.28) ?? skyBlue, skyBlue],
          ).createShader(Rect.fromCircle(center: Offset(lx, ly), radius: baseR * 0.34)),
      );
    }

    // 3. Snowy marshmallow rounded dome head
    final domeRect = Rect.fromLTWH(-baseR * 1.02, -baseR * 0.92, baseR * 2.04, baseR * 1.24);
    final domePath = Path()
      ..moveTo(-baseR * 1.0, baseR * 0.18)
      ..cubicTo(
        -baseR * 1.06,
        -baseR * 0.52,
        -baseR * 0.55,
        -baseR * 0.92,
        0.0,
        -baseR * 0.92,
      )
      ..cubicTo(
        baseR * 0.55,
        -baseR * 0.92,
        baseR * 1.06,
        -baseR * 0.52,
        baseR * 1.0,
        baseR * 0.18,
      )
      ..quadraticBezierTo(0.0, baseR * 0.32, -baseR * 1.0, baseR * 0.18)
      ..close();

    canvas.drawPath(
      domePath,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.22, -0.48),
          radius: 0.98,
          colors: [
            Color.lerp(snowyCrown, keyHighlight, 0.35) ?? snowyCrown,
            snowyCrown,
            Color.lerp(snowyCrown, skyBlue, 0.28) ?? skyBlue,
          ],
          stops: const [0.0, 0.62, 1.0],
        ).createShader(domeRect),
    );

    // Subtle pastel sky-blue spots across upper snowy dome
    final spotPaint = Paint()..color = skyBlue.withValues(alpha: 0.62);
    for (final s in [
      Offset(-baseR * 0.52, -baseR * 0.45),
      Offset(-baseR * 0.24, -baseR * 0.68),
      Offset(baseR * 0.18, -baseR * 0.72),
      Offset(baseR * 0.48, -baseR * 0.48),
      Offset(-baseR * 0.68, -baseR * 0.20),
      Offset(baseR * 0.68, -baseR * 0.22),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(center: s, width: baseR * 0.18, height: baseR * 0.11),
        spotPaint,
      );
    }

    // 4. Warm peach-pink blush ovals
    final blushPaint = Paint()
      ..color = const Color(0xFFFFB8A6).withValues(
        alpha: mood == MochiMood.happy ? 0.65 : 0.48,
      )
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-baseR * 0.44, -baseR * 0.04),
        width: baseR * 0.26,
        height: baseR * 0.14,
      ),
      blushPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(baseR * 0.44, -baseR * 0.04),
        width: baseR * 0.26,
        height: baseR * 0.14,
      ),
      blushPaint,
    );

    // 5. Wide-set glossy obsidian eyes + happy squint
    final isHappySquint =
        boopImpulse > 0.25 || mood == MochiMood.happy || action == MochiAction.celebrateTwirl;
    final eyeBlink = isHappySquint ? 0.36 : 1.0;
    final eyeR = baseR * 0.145;
    for (final side in [-1.0, 1.0]) {
      final ex = side * baseR * 0.32 + lookOffset.dx * 3.0;
      final ey = -baseR * 0.16 + lookOffset.dy * 2.2;
      canvas.save();
      canvas.translate(ex, ey);
      canvas.scale(1.0, eyeBlink);

      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: eyeR * 1.9, height: eyeR * 2.05),
        Paint()..color = const Color(0xFF090D16),
      );
      canvas.drawCircle(
        Offset(-side * eyeR * 0.22, -eyeR * 0.26),
        eyeR * 0.34,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(side * eyeR * 0.24, eyeR * 0.26),
        eyeR * 0.15,
        Paint()..color = const Color(0xFFE0F2FE),
      );
      canvas.restore();
    }

    // 6. Chestnut-brown ':3' (ω) smile — NO pink cat nose!
    final mouthPaint = Paint()
      ..color = const Color(0xFF6B3F2F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, size.width * 0.013)
      ..strokeCap = StrokeCap.round;

    final mx = lookOffset.dx * 2.0;
    final my = -baseR * 0.11;
    if (mood == MochiMood.speaking) {
      final openH = baseR * (0.055 + audioLevel * 0.09);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(mx, my + baseR * 0.03), width: baseR * 0.13, height: openH),
        Paint()..color = const Color(0xFF6B3F2F),
      );
    } else {
      final mouthPath = Path()
        ..moveTo(mx - baseR * 0.095, my)
        ..quadraticBezierTo(mx - baseR * 0.048, my + baseR * 0.06, mx, my)
        ..quadraticBezierTo(mx + baseR * 0.048, my + baseR * 0.06, mx + baseR * 0.095, my);
      canvas.drawPath(mouthPath, mouthPaint);
    }

    // 7. Action sparkle burst particles
    if (aEnv > 0.05 || boopImpulse > 0.15) {
      final burstAlpha = math.max(aEnv, boopImpulse).clamp(0.0, 1.0);
      final sparkPaint = Paint()
        ..color = const Color(0xFF60A5FA).withValues(alpha: burstAlpha * 0.85);
      for (var i = 0; i < 6; i++) {
        final ang = (i / 6) * 2 * math.pi + phase;
        final rad = baseR * (1.02 + (1.0 - burstAlpha) * 0.35);
        canvas.drawCircle(
          Offset(math.cos(ang) * rad, math.sin(ang) * rad * 0.65 - baseR * 0.2),
          baseR * 0.05 * burstAlpha,
          sparkPaint,
        );
      }
    }

    canvas.restore();
  }

  /// Repaints whenever animation tick, mood, audio, look offset, impulses, or config change.
  @override
  bool shouldRepaint(covariant _MochiJellyfishPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.mood != mood ||
      oldDelegate.audioLevel != audioLevel ||
      oldDelegate.lookOffset != lookOffset ||
      oldDelegate.boopImpulse != boopImpulse ||
      oldDelegate.action != action ||
      oldDelegate.actionImpulse != actionImpulse ||
      oldDelegate.config != config;
}
