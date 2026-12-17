// ============================================================================
// atlas_avatar_widget.dart
// Purpose: Renders the interactive Atlas AI companion avatar using either an
//   embedded 3D WebView on supported mobile devices or a native Flutter
//   CustomPainter fallback with 20+ expressions, acts, gestures, and particles.
// Role in app: Used directly or delegated to by `MochiAvatarWidget` when the
//   selected persona is Atlas; reads styling and speed settings from Riverpod
//   (`mochiConfigProvider`) and `atlas_animations.dart`.
// ============================================================================

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../data/models/atlas_animations.dart';
import '../../data/models/mochi_settings.dart';

/// Callback invoked whenever Atlas starts or finishes an animated act.
///
/// Reports the active act's `id` (`null` when back to idle), display `name`,
/// `icon` emoji, 1-based `index`, and `total` available acts.
typedef AtlasActStatusCallback = void Function(
  ({String? id, String name, String icon, int index, int total}) status,
);

/// Lightweight particle model representing one floating emoji in a burst.
class _EmojiParticle {
  /// Creates an emoji burst particle with normalized `(x, y)` coordinates,
  /// velocity `(vx, vy)`, display `emoji`, and remaining `life` (`1.0` to `0.0`).
  _EmojiParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.emoji,
    required this.life,
  });

  /// Horizontal position normalized to widget width (`0.0` to `1.0`).
  double x;

  /// Vertical position normalized to widget height (`0.0` to `1.0`).
  double y;

  /// Horizontal velocity applied per frame.
  double vx;

  /// Vertical velocity applied per frame (negative moves upward).
  double vy;

  /// Emoji character rendered for this particle.
  final String emoji;

  /// Remaining lifetime from `1.0` (newly spawned) down to `0.0` (expired).
  double life;
}

/// Interactive companion avatar widget for the Atlas AI persona.
///
/// Supports tap-to-boop, double-tap random acts, pan gaze tracking / petting,
/// reactive audio-level states, and optional 3D WebView rendering on iOS/Android
/// with automatic fallback to a native `CustomPainter`.
class AtlasAvatarWidget extends ConsumerStatefulWidget {
  /// Creates an `AtlasAvatarWidget`.
  const AtlasAvatarWidget({
    super.key,
    this.size = 220,
    this.mood = MochiMood.idle,
    this.audioLevel = 0.0,
    this.actId,
    this.actTrigger = 0,
    this.showActPill = true,
    this.allowWeb3D = true,
    this.onActStatusChange,
  });

  /// Width and height of the square avatar viewport in logical pixels.
  final double size;

  /// Current emotional mood driving facial expression and WebView state.
  final MochiMood mood;

  /// Normalized microphone or TTS audio level (`0.0` to `1.0`) for reactive motion.
  final double audioLevel;

  /// Optional act identifier or trigger keyword (e.g. `'random_act'`, `'boop'`).
  final String? actId;

  /// Monotonically incremented counter used by parents to replay `actId`.
  final int actTrigger;

  /// Whether to show the floating status pill displaying the current act name.
  final bool showActPill;

  /// Allows loading the remote 3D WebView embed on supported mobile platforms.
  final bool allowWeb3D;

  /// Optional listener notified when the active animation act changes.
  final AtlasActStatusCallback? onActStatusChange;

  /// Creates the mutable state managing animation ticks, gestures, and WebView.
  @override
  ConsumerState<AtlasAvatarWidget> createState() => _AtlasAvatarWidgetState();
}

/// State controller for `AtlasAvatarWidget`, handling frame-by-frame animation,
/// gesture physics, particle bursts, and the optional mobile 3D WebView bridge.
class _AtlasAvatarWidgetState extends ConsumerState<AtlasAvatarWidget>
    with SingleTickerProviderStateMixin {
  // Continuous loop ticker used to advance idle breathing, acts, and bursts.
  late final AnimationController _controller;
  DateTime _lastTick = DateTime.now();
  double _elapsed = 0.0;

  // Interactive gesture state (eye tracking, drag tilt, tap boop, petting).
  Offset _lookOffset = Offset.zero;
  double _dragTiltX = 0.0;
  double _dragTiltY = 0.0;
  double _boopImpulse = 0.0;
  double _petAccum = 0.0;

  // Active scripted act state, auto-act timer, and active emoji particles.
  AtlasAnimationDef? _activeAct;
  double _actElapsed = 0.0;
  double _lastAutoActAt = 0.0;
  final List<String> _recentIds = [];
  final List<_EmojiParticle> _bursts = [];
  String _statusIcon = '✨';
  String _statusName = 'Idle: Gentle Float';
  int _statusIndex = 0;

  // Mobile WebView platform bridge state for the remote 3D embed.
  WebViewController? _webController;
  bool _webViewReady = false;
  bool _webViewFailed = false;

  /// Returns `true` when running inside Flutter widget tests so infinite tickers
  /// and platform WebViews do not hang `pumpAndSettle`.
  bool get _isTestBinding {
    final bindingName = WidgetsBinding.instance.runtimeType.toString();
    return bindingName.contains('TestWidgetsFlutterBinding');
  }

  /// Returns `true` only on Android/iOS when 3D WebView is allowed and not in tests.
  bool get _supportsMobileWebView {
    if (!widget.allowWeb3D || kIsWeb || _isTestBinding) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Initializes the animation ticker and plays any initial `widget.actId`.
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..addListener(_onTick);
    // Defer initial act trigger until after the first frame is built.
    if (widget.actId != null && widget.actId!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) playAct(widget.actId!);
      });
    }
  }

  /// Re-evaluates whether the animation ticker should run when accessibility or
  /// `TickerMode` inherited dependencies change.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  /// Starts or pauses `_controller` based on reduced-motion, `TickerMode`, and tests.
  void _syncTicker() {
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final shouldRun = !_isTestBinding &&
        !reducedMotion &&
        TickerMode.valuesOf(context).enabled;
    if (shouldRun) {
      if (!_controller.isAnimating) {
        // Reset `_lastTick` before resuming so the pause gap does not cause a jump.
        _lastTick = DateTime.now();
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  /// Responds to new `actTrigger` values or live mood/audio updates from the parent.
  @override
  void didUpdateWidget(covariant AtlasAvatarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only fire a new act when the parent bumps `actTrigger` with a non-idle ID.
    if (widget.actTrigger != oldWidget.actTrigger &&
        widget.actId != null &&
        widget.actId != 'idle') {
      if (widget.actId == 'random_act') {
        playRandomAct();
      } else if (widget.actId == 'boop') {
        _triggerBoop();
      } else {
        playAct(widget.actId!);
      }
    }
    // Forward updated mood or voice audio level to the live 3D WebView if ready.
    if (_webViewReady &&
        (oldWidget.mood != widget.mood ||
            oldWidget.audioLevel != widget.audioLevel)) {
      _pushWebState(null, null);
    }
  }

  /// Advances frame delta time, boop decay, act progress, auto-acts, and particles.
  void _onTick() {
    final now = DateTime.now();
    // Clamp `dt` to 60ms max so backgrounding or frame hitches do not skip animations.
    final dt =
        (now.difference(_lastTick).inMicroseconds / 1000000.0).clamp(0.0, 0.06);
    _lastTick = now;

    final config = ref.read(mochiConfigProvider);
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    _elapsed += dt;
    // Smoothly decay tap-boop squish impulse back to zero.
    if (_boopImpulse > 0) {
      _boopImpulse = (_boopImpulse - dt * 2.2).clamp(0.0, 1.0);
    }

    if (_activeAct != null) {
      // Advance the active scripted act scaled by user's animation speed setting.
      _actElapsed += dt * config.atlasAnimSpeed;
      if (_actElapsed >= _activeAct!.durationSec) {
        // Act finished: return avatar status to idle float.
        _activeAct = null;
        _updateStatus(null, 'Idle: Gentle Float', '✨', 0);
      }
    } else if (config.atlasAutoAct &&
        !reducedMotion &&
        !_isTestBinding &&
        _elapsed - _lastAutoActAt > 10.5) {
      // Periodically trigger a silent random idle act when auto-acts are enabled.
      playRandomAct(silent: true);
    }

    // Update burst particle positions and fade them out in reverse iteration order.
    for (var i = _bursts.length - 1; i >= 0; i--) {
      final b = _bursts[i];
      b.x += b.vx * dt * 55;
      b.y += b.vy * dt * 55;
      b.life -= dt * 0.9;
      if (b.life <= 0) _bursts.removeAt(i);
    }
  }

  /// Stores the current act status and notifies `widget.onActStatusChange`.
  void _updateStatus(String? id, String name, String icon, int index) {
    _statusIcon = icon;
    _statusName = name;
    _statusIndex = index;
    widget.onActStatusChange?.call((
      id: id,
      name: name,
      icon: icon,
      index: index,
      total: kAtlasAnimations.length,
    ));
  }

  /// Resolves and starts an Atlas animation act by ID or alias.
  ///
  /// When `silent` is `false`, triggers subtle haptic feedback on real devices.
  void playAct(String actionOrId, {bool silent = false}) {
    final def = resolveAtlasAct(actionOrId);
    if (def == null) return;
    final idx = kAtlasAnimations.indexWhere((a) => a.id == def.id);
    _activeAct = def;
    _actElapsed = 0.0;
    _lastAutoActAt = _elapsed;
    // Keep a short rolling history so consecutive random acts stay varied.
    _recentIds.add(def.id);
    if (_recentIds.length > 5) _recentIds.removeAt(0);
    _spawnBurst(def.particle, 8);
    if (!silent && !_isTestBinding) {
      HapticFeedback.lightImpact();
    }
    _updateStatus(def.id, def.name, def.icon, idx + 1);
    _pushWebState(null, def.id);
    if (mounted) setState(() {});
  }

  /// Picks and plays a random Atlas act while avoiding recently played IDs.
  void playRandomAct({bool silent = false}) {
    final chosen = pickRandomAtlasAct(kAtlasAnimations, _recentIds);
    playAct(chosen.id, silent: silent);
  }

  /// Applies a squish bounce, star burst, and haptic bump when Atlas is tapped.
  void _triggerBoop() {
    _boopImpulse = 1.0;
    _spawnBurst(AtlasParticleBurstType.stars, 7);
    if (!_isTestBinding) HapticFeedback.mediumImpact();
    _pushWebState(null, 'boop');
    if (mounted) setState(() {});
  }

  /// Spawns `count` emoji burst particles of `type` near the center of the avatar.
  void _spawnBurst(AtlasParticleBurstType type, int count) {
    final emojis = switch (type) {
      AtlasParticleBurstType.hearts => const ['💖', '💜', '💕'],
      AtlasParticleBurstType.confetti => const ['🎉', '🎊', '✨', '🌟'],
      AtlasParticleBurstType.music => const ['🎵', '🎶', '✨'],
      AtlasParticleBurstType.zzz => const ['💤', '🌙'],
      AtlasParticleBurstType.cyber => const ['💠', '⚡', '01'],
      AtlasParticleBurstType.lightning => const ['⚡', '💡', '✨'],
      AtlasParticleBurstType.rain => const ['💧', '🌧️'],
      AtlasParticleBurstType.steam => const ['💨', '☁️'],
      AtlasParticleBurstType.shockwave => const ['🌌', '💫', '✨'],
      _ => const ['✨', '⭐', '💫'],
    };
    final rnd = math.Random();
    for (var i = 0; i < count; i++) {
      final ang = rnd.nextDouble() * math.pi * 2;
      final spd = 0.4 + rnd.nextDouble() * 0.9;
      _bursts.add(
        _EmojiParticle(
          x: 0.5 + math.cos(ang) * 0.08,
          y: 0.46 + math.sin(ang) * 0.06,
          vx: math.cos(ang) * spd * 0.008,
          // Rain falls downward (`+vy`), while other burst types float upward (`-vy`).
          vy: type == AtlasParticleBurstType.rain
              ? 0.012
              : -(0.007 + rnd.nextDouble() * 0.012),
          emoji: emojis[i % emojis.length],
          life: 1.0,
        ),
      );
    }
    // Cap total active particles to keep painting fast on rapid taps.
    if (_bursts.length > 26) {
      _bursts.removeRange(0, _bursts.length - 26);
    }
  }

  /// Lazily initializes the mobile `WebViewController` for the 3D Atlas embed.
  ///
  /// Falls back gracefully to the native `CustomPainter` (`_webViewFailed = true`)
  /// if initialization throws, navigation leaves `/mochi-embed`, or loading errors.
  void _initWebViewIfNeeded(MochiConfig config) {
    if (!_supportsMobileWebView || _webController != null || _webViewFailed) {
      return;
    }
    try {
      final cfgJson = jsonEncode(config.toWebJsConfig());
      // Pass initial persona and theme colors via query parameters for instant styling.
      final embedUrl = Uri.https(
        'workspace-campus-web.vercel.app',
        '/mochi-embed',
        {
          'persona': 'atlas',
          'env': config.environment,
          'bg': config.atlasBgTheme,
          'atlasBodyColor': MochiConfig.toHex(config.atlasBodyColor),
          'atlasGlowColor': MochiConfig.toHex(config.atlasGlowColor),
          'atlasRingColor': MochiConfig.toHex(config.atlasRingColor),
          'atlasStarColor': MochiConfig.toHex(config.atlasStarColor),
          'atlasEarStyle': config.atlasEarStyle,
          'atlasAccessory': config.atlasAccessory,
        },
      );
      final ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.transparent)
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (req) {
              // Block unexpected off-embed redirects and fall back to native canvas.
              if (!req.url.contains('/mochi-embed')) {
                if (mounted) setState(() => _webViewFailed = true);
                return NavigationDecision.prevent;
              }
              return NavigationDecision.navigate;
            },
            onPageFinished: (url) {
              if (!mounted) return;
              if (!url.contains('/mochi-embed')) {
                setState(() => _webViewFailed = true);
                return;
              }
              // Fade in the WebView and push the initial Riverpod config + mood to JS.
              setState(() => _webViewReady = true);
              _webController?.runJavaScript(
                'if (window.setMochiState) window.setMochiState({ config: $cfgJson, mood: "${widget.mood.name}" });',
              );
            },
            onWebResourceError: (_) {
              // Network/SSL/resource error: hide WebView and stay on native painter.
              if (mounted) setState(() => _webViewFailed = true);
            },
          ),
        )
        ..loadRequest(embedUrl);
      _webController = ctrl;
    } catch (_) {
      // Defensive fallback if platform WebView creation fails on a device.
      _webViewFailed = true;
    }
  }

  /// Bridges updated `MochiConfig`, mood, audio level, or act triggers into the
  /// embedded WebView page via `window.setMochiState(...)`.
  void _pushWebState(MochiConfig? cfg, String? action) {
    if (!_webViewReady || _webController == null) return;
    final payload = <String, dynamic>{
      'mood': widget.mood.name,
      'audioLevel': widget.audioLevel,
      'config': ?cfg?.toWebJsConfig(),
      'action': ?action,
    };
    _webController!.runJavaScript(
      'if (window.setMochiState) window.setMochiState(${jsonEncode(payload)});',
    );
  }

  /// Disposes the frame animation controller when the widget leaves the tree.
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Builds the background gradient decoration matching `cfg.atlasBgTheme`.
  BoxDecoration _bgDecoration(MochiConfig cfg) {
    return switch (cfg.atlasBgTheme) {
      'cosmic' => const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(26)),
          gradient: RadialGradient(
            center: Alignment(-0.4, -0.4),
            radius: 1.2,
            colors: [Color(0xFF211244), Color(0xFF0A0618), Color(0xFF05030B)],
          ),
        ),
      'nebula' => const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(26)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2B1049), Color(0xFF100A28), Color(0xFF230A3B)],
          ),
        ),
      'aurora' => const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(26)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF062535), Color(0xFF0B112B), Color(0xFF170B33)],
          ),
        ),
      'midnight' => const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(26)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF131827), Color(0xFF06080F)],
          ),
        ),
      'frosted' => const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(26)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEEF2FF), Color(0xFFF5F3FF), Color(0xFFFDF2F8)],
          ),
        ),
      _ => const BoxDecoration(color: Colors.transparent),
    };
  }

  /// Builds the themed avatar container, rendering either the 3D WebView stack
  /// or the native painter along with the optional top act status pill.
  @override
  Widget build(BuildContext context) {
    final config = ref.watch(mochiConfigProvider);

    // Sync live customization changes (colors, accessories, theme) to the WebView.
    ref.listen<MochiConfig>(mochiConfigProvider, (prev, next) {
      _pushWebState(next, null);
    });

    // Use WebView 3D embed only on mobile when enabled and error-free; otherwise
    // render purely with the native CustomPainter canvas.
    final core = _supportsMobileWebView && config.useWeb3D && !_webViewFailed
        ? _buildWebOrPainter(config)
        : _buildNativePainter(config);

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: _bgDecoration(config),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Main avatar canvas or WebView layer.
          core,
          // Optional top pill showing the current animation name and act counter.
          if (widget.showActPill)
            Positioned(
              top: 8,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF090D1A).withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: const Color(0xFFC084FC).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_statusIcon, style: const TextStyle(fontSize: 11)),
                    const SizedBox(width: 5),
                    Text(
                      _statusName,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFF3E8FF),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFFA855F7).withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _statusIndex > 0
                            ? '$_statusIndex/${kAtlasAnimations.length}'
                            : '${kAtlasAnimations.length} Acts',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFE9D5FF),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Renders the native painter underneath the 3D WebView so the user sees an
  /// immediate avatar while the remote embed loads and fades in.
  Widget _buildWebOrPainter(MochiConfig config) {
    _initWebViewIfNeeded(config);
    return Stack(
      children: [
        _buildNativePainter(config),
        if (_webController != null)
          AnimatedOpacity(
            opacity: _webViewReady ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 260),
            child: WebViewWidget(controller: _webController!),
          ),
      ],
    );
  }

  /// Builds the interactive native `CustomPaint` surface with tap, double-tap,
  /// and drag/pet gesture handlers wrapped in a `RepaintBoundary`.
  Widget _buildNativePainter(MochiConfig config) {
    return GestureDetector(
      onTap: _triggerBoop,
      onDoubleTap: () => playRandomAct(),
      onPanUpdate: (details) {
        // Normalize pointer position to [-1, 1] relative to the center for eye tracking.
        final normX = ((details.localPosition.dx / widget.size) - 0.5) * 2;
        final normY = ((details.localPosition.dy / widget.size) - 0.5) * 2;
        // Accumulate drag distance so sustained petting triggers the love-struck act.
        _petAccum += details.delta.dx.abs() + details.delta.dy.abs();
        if (_petAccum > 160) {
          _petAccum = 0;
          playAct('love_struck_float');
        }
        _lookOffset = Offset(normX.clamp(-1.0, 1.0), normY.clamp(-1.0, 1.0));
        _dragTiltY = (_dragTiltY + details.delta.dx * 0.01).clamp(-0.6, 0.6);
        _dragTiltX = (_dragTiltX + details.delta.dy * 0.01).clamp(-0.4, 0.4);
        // When ticker is paused (e.g. reduced motion), request a manual repaint.
        if (!_controller.isAnimating && mounted) {
          setState(() {});
        }
      },
      onPanEnd: (_) {
        // Spring eyes and tilt back to neutral once the finger lifts.
        _petAccum = 0;
        _lookOffset = Offset.zero;
        _dragTiltX = 0;
        _dragTiltY = 0;
        if (!_controller.isAnimating && mounted) {
          setState(() {});
        }
      },
      // Isolate high-frequency canvas repaints from surrounding widgets.
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final reduced =
                MediaQuery.maybeOf(context)?.disableAnimations ?? false;
            return CustomPaint(
              size: Size.square(widget.size),
              painter: _AtlasCompanionPainter(
                config: config,
                mood: widget.mood,
                audioLevel: widget.audioLevel,
                elapsed: _elapsed,
                lookOffset: _lookOffset,
                dragTilt: Offset(_dragTiltX, _dragTiltY),
                boopImpulse: _boopImpulse,
                activeAct: _activeAct,
                actElapsed: _actElapsed,
                bursts: _bursts,
                reducedMotion: reduced,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Layered `CustomPainter` that draws Atlas's ceramic dome, orbital rings,
/// articulated floating hands, accessories, expressions, and emoji bursts.
class _AtlasCompanionPainter extends CustomPainter {
  /// Creates an `_AtlasCompanionPainter` snapshot for the current frame.
  _AtlasCompanionPainter({
    required this.config,
    required this.mood,
    required this.audioLevel,
    required this.elapsed,
    required this.lookOffset,
    required this.dragTilt,
    required this.boopImpulse,
    required this.activeAct,
    required this.actElapsed,
    required this.bursts,
    required this.reducedMotion,
  });

  /// Visual customization options (colors, ear style, accessory, particle theme).
  final MochiConfig config;

  /// Current AI mood used when no scripted act overrides the expression.
  final MochiMood mood;

  /// Voice/audio input level (`0.0` to `1.0`).
  final double audioLevel;

  /// Total elapsed animation seconds for continuous floating and orbiting.
  final double elapsed;

  /// Normalized gaze offset (`-1.0` to `1.0` per axis) from pan interaction.
  final Offset lookOffset;

  /// Temporary tilt offset accumulated while the user drags across Atlas.
  final Offset dragTilt;

  /// Decaying squish impulse (`1.0` to `0.0`) triggered when tapped.
  final double boopImpulse;

  /// Currently playing scripted act, or `null` when idling.
  final AtlasAnimationDef? activeAct;

  /// Elapsed seconds inside `activeAct`.
  final double actElapsed;

  /// Active floating emoji burst particles rendered in front of Atlas.
  final List<_EmojiParticle> bursts;

  /// Whether OS reduced-motion is enabled (freezes idle float and orbital loops).
  final bool reducedMotion;

  /// Picks the facial expression: active act overrides boop, which overrides mood.
  AtlasExpression _resolveExpr() {
    if (activeAct != null) return activeAct!.expr;
    if (boopImpulse > 0.25) return AtlasExpression.happy;
    return switch (mood) {
      MochiMood.happy => AtlasExpression.happy,
      MochiMood.listening => AtlasExpression.surprised,
      MochiMood.thinking => AtlasExpression.thinking,
      MochiMood.speaking => AtlasExpression.cat,
      MochiMood.confused => AtlasExpression.thinking,
      MochiMood.alert => AtlasExpression.surprised,
      MochiMood.idle => AtlasExpression.normal,
    };
  }

  /// Paints Atlas back-to-front: aura particles, back ring, body, hands, front ring, and bursts.
  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width, size.height);
    // Compute gentle idle breathing and vertical bobbing (disabled under reduced motion).
    final floatY = reducedMotion ? 0.0 : math.sin(elapsed * 2.1) * 0.05;
    final breathX = reducedMotion ? 1.0 : 1.0 - math.sin(elapsed * 2.1) * 0.018;
    final breathY = reducedMotion ? 1.0 : 1.0 + math.sin(elapsed * 2.1) * 0.022;

    // Evaluate kinematic transforms from the active act if one is playing.
    AtlasKinematicFrame k = const AtlasKinematicFrame();
    if (activeAct != null) {
      final p = (actElapsed / activeAct!.durationSec).clamp(0.0, 1.0);
      k = activeAct!.evaluate(actElapsed, p);
    }

    // Add elastic volume-preserving squash-and-stretch on boop taps.
    final squishBounce = boopImpulse > 0.01
        ? math.sin(boopImpulse * math.pi * 3) * boopImpulse * 0.14
        : 0.0;
    final sx = (breathX * k.sx + squishBounce) * config.atlasScale;
    final sy = (breathY * k.sy - squishBounce) * config.atlasScale;
    // Simulate pseudo-3D Y-axis spin by compressing horizontal scale at turn edges.
    final bodyCosSpin =
        (math.cos(k.spinY).abs() * 0.72 + 0.28).clamp(0.28, 1.0);

    final bodyColor = Color(config.atlasBodyColor);
    final glowColor = Color(config.atlasGlowColor);
    final ringColor = Color(config.atlasRingColor);
    final starColor = Color(config.atlasStarColor);

    final cx = size.width / 2 + k.x * unit * 0.22 + dragTilt.dy * unit * 0.04;
    final cy = size.height * 0.54 -
        (floatY + k.y) * unit * 0.16 +
        dragTilt.dx * unit * 0.04;
    final bodyR = unit * 0.255;

    // 1. Ambient Orbiting Aura Particles
    final particleColor = switch (config.atlasParticleStyle) {
      'hearts' => const Color(0xFFF472B6),
      'cyber' => const Color(0xFF38BDF8),
      'fireflies' => const Color(0xFFFDE047),
      'snow' => Colors.white,
      _ => const Color(0xFFE9D5FF),
    };
    for (var i = 0; i < 14; i++) {
      final ang = (i / 14) * math.pi * 2 +
          (reducedMotion ? 0 : elapsed * 0.35 * (i.isEven ? 1 : -0.7));
      final rad = bodyR * (1.42 + (i % 3) * 0.26);
      final px = size.width / 2 + math.cos(ang) * rad;
      final py = size.height * 0.52 + math.sin(ang * 1.3) * rad * 0.72;
      canvas.drawCircle(
        Offset(px, py),
        unit * (0.008 + (i % 3) * 0.004),
        Paint()
          ..color =
              particleColor.withValues(alpha: 0.35 + 0.35 * math.sin(elapsed * 2 + i).abs()),
      );
    }

    // 2. Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height * 0.89),
        width: bodyR * (1.7 - k.y * 0.4).clamp(0.9, 2.0),
        height: bodyR * 0.20,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // 3. Soft Outer Aura Bloom
    final isLightBody = bodyColor.computeLuminance() > 0.35;
    canvas.drawCircle(
      Offset(cx, cy),
      bodyR * 1.56 * k.visorGlow.clamp(0.8, 1.5),
      Paint()
        ..shader = RadialGradient(
          colors: [
            glowColor.withValues(alpha: isLightBody ? 0.24 : 0.34),
            glowColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: bodyR * 1.56)),
    );

    // 4. Back half of Orbital Ring
    // Draw only the upper arc (`pi`..`2*pi`) first so the body occludes it naturally.
    final ringW = bodyR * 1.85 * k.ringScale;
    final ringH = bodyR * 0.44 * k.ringScale;
    canvas.save();
    canvas.translate(cx, cy + bodyR * 0.08);
    canvas.rotate(-0.22 + k.rotZ * 0.4);
    final ringPaint = Paint()
      ..color = ringColor.withValues(alpha: isLightBody ? 0.65 : 0.78)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2.0, bodyR * 0.075);
    canvas.drawArc(
      Rect.fromCenter(center: Offset.zero, width: ringW * 2, height: ringH * 2),
      math.pi,
      math.pi,
      false,
      ringPaint,
    );
    if (config.atlasDoubleRing) {
      canvas.drawArc(
        Rect.fromCenter(
            center: Offset.zero, width: ringW * 2.25, height: ringH * 2.25),
        math.pi,
        math.pi,
        false,
        Paint()
          ..color = glowColor.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.4, bodyR * 0.04),
      );
    }
    canvas.restore();

    // Transform canvas into Atlas's local body space for ears, dome, face, and hands.
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(k.rotZ + dragTilt.dy * 0.15);
    canvas.scale(sx * bodyCosSpin, sy);

    // 5. Ears behind dome
    _paintEars(canvas, bodyR, bodyColor, glowColor, k.ear);

    // 6. Sculpted Iridescent Ceramic Companion Dome
    final bodyRect =
        Rect.fromCenter(center: Offset.zero, width: bodyR * 2.16, height: bodyR * 1.96);
    canvas.drawOval(
      bodyRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.36, -0.46),
          radius: 1.08,
          colors: isLightBody
              ? [
                  Color.lerp(bodyColor, Colors.white, 0.72) ?? Colors.white,
                  bodyColor,
                  Color.lerp(bodyColor, glowColor, 0.28) ?? glowColor,
                ]
              : [
                  Color.lerp(bodyColor, Colors.white, 0.36) ?? bodyColor,
                  bodyColor,
                  Color.lerp(bodyColor, Colors.black, 0.55) ?? Colors.black,
                ],
          stops: const [0.0, 0.56, 1.0],
        ).createShader(bodyRect),
    );
    // Iridescent rim light contour
    canvas.drawOval(
      bodyRect,
      Paint()
        ..color = isLightBody
            ? Colors.white.withValues(alpha: 0.58)
            : glowColor.withValues(alpha: 0.52)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, bodyR * 0.04),
    );
    // Soft glossy glass highlight on upper dome
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-bodyR * 0.32, -bodyR * 0.56),
        width: bodyR * 0.84,
        height: bodyR * 0.26,
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: isLightBody ? 0.52 : 0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    late Offset faceCenter;
    if (!isLightBody) {
      // Metallic Gimbal Collar & Curved Obsidian Visor for dark stealth themes
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(0, bodyR * 0.72),
            width: bodyR * 1.24,
            height: bodyR * 0.24,
          ),
          Radius.circular(bodyR * 0.12),
        ),
        Paint()..color = const Color(0xFF0F172A),
      );
      canvas.drawCircle(
        Offset(0, bodyR * 0.76),
        bodyR * 0.14,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.white, glowColor],
          ).createShader(
              Rect.fromCircle(center: Offset(0, bodyR * 0.76), radius: bodyR * 0.16)),
      );

      final visorRect = Rect.fromCenter(
        center: Offset(lookOffset.dx * bodyR * 0.05, -bodyR * 0.06 + lookOffset.dy * bodyR * 0.04),
        width: bodyR * 1.56,
        height: bodyR * 1.04,
      );
      final visorRRect =
          RRect.fromRectAndRadius(visorRect, Radius.circular(bodyR * 0.48));
      canvas.drawRRect(
        visorRRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F172A), Color(0xFF050711)],
          ).createShader(visorRect),
      );
      canvas.drawRRect(
        visorRRect,
        Paint()
          ..color = ringColor.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      faceCenter = visorRect.center;
    } else {
      // Ceramic direct-surface face matching Web Atlas (no obsidian box cutout)
      faceCenter = Offset(
        lookOffset.dx * bodyR * 0.06,
        -bodyR * 0.02 + lookOffset.dy * bodyR * 0.05,
      );
    }

    // 9. Facial Expression (20 Expressions + Eyes Tracking + Blink)
    _paintFace(
      canvas,
      faceCenter,
      bodyR,
      _resolveExpr(),
      glowColor,
      isLightBody: isLightBody,
    );

    // 10. Accessories
    _paintAccessory(canvas, bodyR, ringColor, glowColor);

    // 11. Articulated Floating Hover Hands
    _paintHand(
      canvas,
      Offset(-bodyR * 1.22 + k.handLX * bodyR, bodyR * 0.2 - k.handLY * bodyR),
      k.handLRot,
      bodyR,
      bodyColor,
      glowColor,
    );
    _paintHand(
      canvas,
      Offset(bodyR * 1.22 + k.handRX * bodyR, bodyR * 0.2 - k.handRY * bodyR),
      k.handRRot,
      bodyR,
      bodyColor,
      glowColor,
    );

    canvas.restore();

    // 12. Front half of Orbital Ring + Orbiting Stardust Beads
    // Draw the lower arc (`0`..`pi`) after the body so the ring wraps around Atlas.
    canvas.save();
    canvas.translate(cx, cy + bodyR * 0.08);
    canvas.rotate(-0.22 + k.rotZ * 0.4);
    canvas.drawArc(
      Rect.fromCenter(center: Offset.zero, width: ringW * 2, height: ringH * 2),
      0,
      math.pi,
      false,
      ringPaint..color = ringColor.withValues(alpha: 0.92),
    );
    for (var i = 0; i < 6; i++) {
      final ba = (i / 6) * math.pi * 2 +
          (reducedMotion ? 0 : elapsed * 0.85 * k.ringSpd);
      // Only paint stardust beads on the front half (`sin >= -0.2`) in front of the body.
      if (math.sin(ba) >= -0.2) {
        canvas.drawCircle(
          Offset(math.cos(ba) * ringW, math.sin(ba) * ringH),
          math.max(2.2, bodyR * 0.05),
          Paint()..color = Colors.white,
        );
      }
    }
    canvas.restore();

    // 13. 4-Point Northstar Sparkle Beacon
    final starAng = reducedMotion ? 0.4 : elapsed * 0.55;
    final starPos = Offset(
      cx + math.cos(starAng) * bodyR * 1.48,
      cy - bodyR * 0.92 + math.sin(starAng * 1.4) * bodyR * 0.16,
    );
    _paintNorthstar(canvas, starPos, bodyR * 0.2 * k.starScale, starColor);

    // 14. Floating Emoji Bursts
    for (final b in bursts) {
      final tp = TextPainter(
        text: TextSpan(
          text: b.emoji,
          style: TextStyle(
            fontSize: (unit * 0.08).clamp(11.0, 22.0),
            color: Colors.white.withValues(alpha: b.life.clamp(0.0, 1.0)),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(b.x * size.width, b.y * size.height));
    }
  }

  /// Paints the selected ear/headgear style (`halo`, `antenna`, `bunny`, `bear`,
  /// `horns`, or default `cat`) behind the head dome.
  void _paintEars(
    Canvas canvas,
    double bodyR,
    Color bodyColor,
    Color glowColor,
    double wiggle,
  ) {
    final style = config.atlasEarStyle;
    final p = Paint()..color = bodyColor;
    final tipP = Paint()..color = glowColor;

    if (style == 'halo') {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, -bodyR * 1.18),
          width: bodyR * 1.18,
          height: bodyR * 0.24,
        ),
        Paint()
          ..color = const Color(0xFFFDE047)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(3.0, bodyR * 0.09),
      );
      return;
    }

    if (style == 'antenna') {
      final tipOffset = Offset(math.sin(elapsed * 4) * bodyR * 0.08, -bodyR * 1.38);
      canvas.drawLine(
        Offset(0, -bodyR * 0.94),
        tipOffset,
        Paint()
          ..color = const Color(0xFFCBD5E1)
          ..strokeWidth = 3,
      );
      canvas.drawCircle(tipOffset, bodyR * 0.12, tipP);
      return;
    }

    // Paired symmetric ears (`-1.0` = left, `1.0` = right).
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(side * bodyR * 0.56, -bodyR * 0.78);
      canvas.rotate(side * (0.38 - wiggle));

      if (style == 'bunny') {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset(0, -bodyR * 0.34),
                width: bodyR * 0.28,
                height: bodyR * 0.78),
            Radius.circular(bodyR * 0.14),
          ),
          p,
        );
      } else if (style == 'bear') {
        canvas.drawCircle(Offset(0, -bodyR * 0.06), bodyR * 0.28, p);
        canvas.drawCircle(Offset(0, -bodyR * 0.04), bodyR * 0.14, tipP);
      } else if (style == 'horns') {
        final path = Path()
          ..moveTo(-bodyR * 0.14, 0)
          ..lineTo(side * bodyR * 0.14, -bodyR * 0.52)
          ..lineTo(bodyR * 0.14, 0)
          ..close();
        canvas.drawPath(path, Paint()..color = const Color(0xFFE11D48));
      } else {
        // cat default
        final path = Path()
          ..moveTo(-bodyR * 0.24, 0)
          ..lineTo(0, -bodyR * 0.46)
          ..lineTo(bodyR * 0.24, 0)
          ..close();
        canvas.drawPath(path, p);
        final inner = Path()
          ..moveTo(-bodyR * 0.13, -bodyR * 0.04)
          ..lineTo(0, -bodyR * 0.3)
          ..lineTo(bodyR * 0.13, -bodyR * 0.04)
          ..close();
        canvas.drawPath(inner, tipP);
      }
      canvas.restore();
    }
  }

  /// Paints one floating oval hover hand with a glowing palm core at `center`.
  void _paintHand(
    Canvas canvas,
    Offset center,
    double rot,
    double bodyR,
    Color bodyColor,
    Color glowColor,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rot);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
          center: Offset.zero, width: bodyR * 0.28, height: bodyR * 0.42),
      Radius.circular(bodyR * 0.14),
    );
    final isLight = bodyColor.computeLuminance() > 0.35;
    canvas.drawRRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.4),
          colors: isLight
              ? [
                  Color.lerp(bodyColor, Colors.white, 0.65) ?? Colors.white,
                  bodyColor,
                  Color.lerp(bodyColor, glowColor, 0.25) ?? glowColor,
                ]
              : [
                  Color.lerp(bodyColor, Colors.white, 0.35) ?? bodyColor,
                  bodyColor,
                ],
        ).createShader(rect.outerRect),
    );
    canvas.drawCircle(
      Offset(0, bodyR * 0.04),
      bodyR * 0.075,
      Paint()..color = glowColor.withValues(alpha: 0.85),
    );
    canvas.restore();
  }

  /// Paints blush cheeks, expressive eyes with gaze tracking/blinking, and mouth.
  void _paintFace(
    Canvas canvas,
    Offset center,
    double bodyR,
    AtlasExpression expr,
    Color glowColor, {
    bool isLightBody = true,
  }) {
    final eyeTrackX = lookOffset.dx * bodyR * 0.09;
    final eyeTrackY = lookOffset.dy * bodyR * 0.07;
    // Brief periodic blink every ~1.8s when idle and motion is enabled.
    final blinkWave =
        reducedMotion ? 1.0 : ((elapsed * 0.55) % 1.0 > 0.94 ? 0.15 : 1.0);
    final eyeDx = bodyR * 0.34;
    final eyeY = center.dy - bodyR * 0.06 + eyeTrackY;

    // Blush
    final blushAlpha =
        (expr == AtlasExpression.shy || expr == AtlasExpression.love) ? 0.56 : 0.32;
    final blushP = Paint()
      ..color = const Color(0xFFF472B6).withValues(alpha: blushAlpha)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(center.dx - eyeDx * 1.15, center.dy + bodyR * 0.14),
          width: bodyR * 0.28,
          height: bodyR * 0.14),
      blushP,
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(center.dx + eyeDx * 1.15, center.dy + bodyR * 0.14),
          width: bodyR * 0.28,
          height: bodyR * 0.14),
      blushP,
    );

    // Choose high-contrast ink for light ceramic domes or glowing neon for dark visors.
    final inkColor = isLightBody
        ? const Color(0xFF1E1538)
        : (expr == AtlasExpression.matrix
            ? const Color(0xFF4ADE80)
            : const Color(0xFFE0F2FE));
    final neonStroke = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.2, bodyR * 0.06)
      ..strokeCap = StrokeCap.round;

    for (final side in [-1.0, 1.0]) {
      final ex = center.dx + side * eyeDx + eyeTrackX;
      if (expr == AtlasExpression.happy || expr == AtlasExpression.laugh) {
        // Upward crescent arcs (`^ ^`) for happy/laughing expressions.
        canvas.drawArc(
          Rect.fromCenter(
              center: Offset(ex, eyeY + bodyR * 0.04),
              width: bodyR * 0.28,
              height: bodyR * 0.24),
          math.pi * 1.1,
          math.pi * 0.8,
          false,
          neonStroke,
        );
      } else if (expr == AtlasExpression.wink && side > 0) {
        // Right eye winks while left eye falls through to normal open eye.
        canvas.drawArc(
          Rect.fromCenter(
              center: Offset(ex, eyeY + bodyR * 0.03),
              width: bodyR * 0.26,
              height: bodyR * 0.18),
          math.pi * 1.15,
          math.pi * 0.7,
          false,
          neonStroke,
        );
      } else if (expr == AtlasExpression.heart || expr == AtlasExpression.love) {
        final tp = TextPainter(
          text: TextSpan(
            text: '💖',
            style: TextStyle(fontSize: bodyR * 0.26),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(ex - tp.width / 2, eyeY - tp.height / 2));
      } else if (expr == AtlasExpression.star ||
          expr == AtlasExpression.mindblown) {
        _paintNorthstar(
          canvas,
          Offset(ex, eyeY),
          bodyR * 0.14,
          const Color(0xFFFDE047),
        );
      } else if (expr == AtlasExpression.sleepy) {
        canvas.drawArc(
          Rect.fromCenter(
              center: Offset(ex, eyeY),
              width: bodyR * 0.26,
              height: bodyR * 0.14),
          0.1,
          math.pi - 0.2,
          false,
          neonStroke,
        );
      } else if (expr == AtlasExpression.cool) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset(ex, eyeY),
                width: bodyR * 0.38,
                height: bodyR * 0.2),
            Radius.circular(bodyR * 0.05),
          ),
          Paint()..color = const Color(0xFF38BDF8),
        );
      } else {
        // Standard glossy oval eye with dual specular catchlights and blink scaling.
        canvas.save();
        canvas.translate(ex, eyeY);
        canvas.scale(1.0, blinkWave);
        final eyeFill = Paint()
          ..shader = isLightBody
              ? null
              : RadialGradient(
                  colors: [Colors.white, glowColor],
                ).createShader(Rect.fromCircle(center: Offset.zero, radius: bodyR * 0.16));
        if (isLightBody) {
          eyeFill.color = const Color(0xFF1B1333);
        }
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset.zero,
              width: bodyR * 0.22,
              height: bodyR * (expr == AtlasExpression.surprised ? 0.3 : 0.26)),
          eyeFill,
        );
        canvas.drawCircle(
          Offset(-bodyR * 0.04, -bodyR * 0.055),
          bodyR * 0.048,
          Paint()..color = Colors.white,
        );
        canvas.drawCircle(
          Offset(bodyR * 0.045, bodyR * 0.045),
          bodyR * 0.024,
          Paint()..color = Colors.white.withValues(alpha: 0.85),
        );
        canvas.restore();
      }
    }

    // Mouth
    final mx = center.dx + eyeTrackX * 0.6;
    final my = center.dy + bodyR * 0.24 + eyeTrackY * 0.5;
    if (expr == AtlasExpression.surprised || expr == AtlasExpression.mindblown) {
      canvas.drawCircle(
        Offset(mx, my),
        bodyR * 0.08,
        Paint()..color = const Color(0xFFF43F5E),
      );
    } else if (expr == AtlasExpression.laugh) {
      canvas.drawArc(
        Rect.fromCenter(
            center: Offset(mx, my - bodyR * 0.04),
            width: bodyR * 0.26,
            height: bodyR * 0.22),
        0,
        math.pi,
        true,
        Paint()..color = const Color(0xFFFB7185),
      );
    } else if (expr == AtlasExpression.sad ||
        expr == AtlasExpression.cry ||
        expr == AtlasExpression.angry) {
      canvas.drawArc(
        Rect.fromCenter(
            center: Offset(mx, my + bodyR * 0.07),
            width: bodyR * 0.22,
            height: bodyR * 0.16),
        math.pi * 1.15,
        math.pi * 0.7,
        false,
        neonStroke,
      );
    } else {
      canvas.drawArc(
        Rect.fromCenter(
            center: Offset(mx, my - bodyR * 0.02),
            width: bodyR * 0.22,
            height: bodyR * 0.14),
        0.15,
        math.pi - 0.3,
        false,
        neonStroke,
      );
    }
  }

  /// Paints the configured wearable accessory (`crown`, `shades`, `wizard`,
  /// `headphones`, `bowtie`, or `hairpin`).
  void _paintAccessory(
    Canvas canvas,
    double bodyR,
    Color ringColor,
    Color glowColor,
  ) {
    final acc = config.atlasAccessory;
    if (acc == 'crown') {
      final path = Path()
        ..moveTo(-bodyR * 0.32, -bodyR * 0.92)
        ..lineTo(-bodyR * 0.24, -bodyR * 1.24)
        ..lineTo(-bodyR * 0.08, -bodyR * 1.05)
        ..lineTo(0, -bodyR * 1.3)
        ..lineTo(bodyR * 0.08, -bodyR * 1.05)
        ..lineTo(bodyR * 0.24, -bodyR * 1.24)
        ..lineTo(bodyR * 0.32, -bodyR * 0.92)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0xFFFACC15));
    } else if (acc == 'shades') {
      final glassP = Paint()..color = const Color(0xFF020617);
      final frameP = Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      for (final side in [-1.0, 1.0]) {
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(side * bodyR * 0.34, -bodyR * 0.1),
              width: bodyR * 0.44,
              height: bodyR * 0.24),
          Radius.circular(bodyR * 0.06),
        );
        canvas.drawRRect(r, glassP);
        canvas.drawRRect(r, frameP);
      }
      canvas.drawLine(
        Offset(-bodyR * 0.12, -bodyR * 0.1),
        Offset(bodyR * 0.12, -bodyR * 0.1),
        frameP,
      );
    } else if (acc == 'wizard') {
      final brimP = Paint()..color = const Color(0xFF4338CA);
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(0, -bodyR * 0.88),
            width: bodyR * 1.4,
            height: bodyR * 0.26),
        brimP,
      );
      final cone = Path()
        ..moveTo(-bodyR * 0.46, -bodyR * 0.88)
        ..lineTo(bodyR * 0.08, -bodyR * 1.65)
        ..lineTo(bodyR * 0.46, -bodyR * 0.88)
        ..close();
      canvas.drawPath(cone, brimP);
    } else if (acc == 'headphones') {
      canvas.drawArc(
        Rect.fromCenter(
            center: Offset.zero, width: bodyR * 2.18, height: bodyR * 2.18),
        math.pi * 1.05,
        math.pi * 0.9,
        false,
        Paint()
          ..color = const Color(0xFFE2E8F0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(3.5, bodyR * 0.1),
      );
      for (final side in [-1.0, 1.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset(side * bodyR * 1.06, -bodyR * 0.05),
                width: bodyR * 0.22,
                height: bodyR * 0.56),
            Radius.circular(bodyR * 0.1),
          ),
          Paint()..color = glowColor,
        );
      }
    } else if (acc == 'bowtie') {
      final p = Paint()..color = const Color(0xFFF43F5E);
      final left = Path()
        ..moveTo(0, bodyR * 0.72)
        ..lineTo(-bodyR * 0.26, bodyR * 0.58)
        ..lineTo(-bodyR * 0.26, bodyR * 0.86)
        ..close();
      final right = Path()
        ..moveTo(0, bodyR * 0.72)
        ..lineTo(bodyR * 0.26, bodyR * 0.58)
        ..lineTo(bodyR * 0.26, bodyR * 0.86)
        ..close();
      canvas.drawPath(left, p);
      canvas.drawPath(right, p);
    } else if (acc == 'hairpin') {
      _paintNorthstar(
        canvas,
        Offset(bodyR * 0.55, -bodyR * 0.72),
        bodyR * 0.18,
        const Color(0xFFFDE047),
      );
    }
  }

  /// Paints a concave 4-point sparkle star centered at `center` with radius `r`.
  void _paintNorthstar(Canvas canvas, Offset center, double r, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  /// Always repaints when triggered by the animation controller or gesture updates.
  @override
  bool shouldRepaint(covariant _AtlasCompanionPainter oldDelegate) => true;
}
