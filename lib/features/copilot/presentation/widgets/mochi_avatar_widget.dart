import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../data/models/mochi_settings.dart';

class MochiAvatarWidget extends ConsumerStatefulWidget {
  const MochiAvatarWidget({
    super.key,
    this.size = 180,
    this.mood = MochiMood.idle,
    this.audioLevel = 0.0,
    this.boopTrigger = 0,
    this.allowWeb3D = true,
  });

  final double size;
  final MochiMood mood;
  final double audioLevel;
  final int boopTrigger;
  final bool allowWeb3D;

  @override
  ConsumerState<MochiAvatarWidget> createState() => _MochiAvatarWidgetState();
}

class _MochiAvatarWidgetState extends ConsumerState<MochiAvatarWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  WebViewController? _webController;
  bool _webViewFailed = false;
  bool _webViewReady = false;
  Offset _lookOffset = Offset.zero;
  double _boopImpulse = 0.0;
  int _lastBoopTrigger = 0;

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  bool get _supportsMobileWebView =>
      !kIsWeb &&
      !_isTestBinding &&
      widget.allowWeb3D &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..addListener(() {
        if (_boopImpulse > 0.001) {
          _boopImpulse *= 0.90;
        } else {
          _boopImpulse = 0.0;
        }
      });

    if (!_isTestBinding) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant MochiAvatarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.boopTrigger != _lastBoopTrigger) {
      _lastBoopTrigger = widget.boopTrigger;
      _triggerBoop();
    }
    if (widget.mood != oldWidget.mood || widget.audioLevel != oldWidget.audioLevel) {
      _syncWebState();
    }
  }

  void _initWebViewIfNeeded(MochiConfig config) {
    if (_webController != null || !_supportsMobileWebView || !config.useWeb3D || _webViewFailed) {
      return;
    }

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

    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _webViewReady = true);
              _syncWebConfig(ref.read(mochiConfigProvider));
              _syncWebState();
            }
          },
          onWebResourceError: (_) {
            if (mounted) {
              setState(() => _webViewFailed = true);
            }
          },
        ),
      )
      ..loadRequest(uri);

    _webController = ctrl;
  }

  void _syncWebConfig(MochiConfig config) {
    if (!_webViewReady || _webController == null) return;
    final payload = jsonEncode(config.toWebJsConfig());
    _webController!.runJavaScript(
      'if (window.setMochiConfig) window.setMochiConfig($payload);',
    );
  }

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

  void _triggerBoop() {
    _boopImpulse = 1.0;
    if (_webViewReady && _webController != null) {
      _webController!.runJavaScript(
        'if (window.setMochiState) window.setMochiState({ boop: true });',
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(mochiConfigProvider);

    ref.listen<MochiConfig>(mochiConfigProvider, (prev, next) {
      _syncWebConfig(next);
    });

    if (_supportsMobileWebView && config.useWeb3D && !_webViewFailed) {
      _initWebViewIfNeeded(config);
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            children: [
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

    return _buildNativePainter(config);
  }

  Widget _buildNativePainter(MochiConfig config) {
    return GestureDetector(
      onTap: _triggerBoop,
      onPanUpdate: (details) {
        final norm = Offset(
          ((details.localPosition.dx / widget.size) - 0.5) * 2,
          ((details.localPosition.dy / widget.size) - 0.5) * 2,
        );
        setState(() {
          _lookOffset = Offset(
            norm.dx.clamp(-1.0, 1.0),
            norm.dy.clamp(-1.0, 1.0),
          );
        });
      },
      onPanEnd: (_) => setState(() => _lookOffset = Offset.zero),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            size: Size.square(widget.size),
            painter: _MochiPuffPainter(
              config: config,
              mood: widget.mood,
              audioLevel: widget.audioLevel,
              t: _controller.value,
              lookOffset: _lookOffset,
              boopImpulse: _boopImpulse,
            ),
          );
        },
      ),
    );
  }
}

class _MochiPuffPainter extends CustomPainter {
  _MochiPuffPainter({
    required this.config,
    required this.mood,
    required this.audioLevel,
    required this.t,
    required this.lookOffset,
    required this.boopImpulse,
  });

  final MochiConfig config;
  final MochiMood mood;
  final double audioLevel;
  final double t;
  final Offset lookOffset;
  final double boopImpulse;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = t * 2 * math.pi;
    final sens = config.reactionSensitivity;
    final speakingBoost =
        mood == MochiMood.speaking ? (0.35 + audioLevel * 0.9) * sens : 0.0;
    final breathSpeed = mood == MochiMood.thinking ? 2.0 : 1.0;
    final breath = math.sin(phase * breathSpeed) * (0.035 + speakingBoost * 0.03);
    final jumpY =
        (math.sin(phase * breathSpeed) * 3.0 + boopImpulse * -14.0) *
            (size.height / 180);

    final tiltAngle = mood == MochiMood.confused
        ? 0.12
        : mood == MochiMood.thinking
            ? -0.07
            : math.sin(phase) * 0.03;

    final cx = size.width / 2 + lookOffset.dx * 4;
    final cy = size.height * 0.54 + jumpY;
    final baseR = size.width * 0.34;

    canvas.save();

    // Backdrop environment tint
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

    // Contact shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.89),
        width: baseR * (1.8 - boopImpulse * 0.35),
        height: baseR * 0.32,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    canvas.translate(cx, cy);
    canvas.rotate(tiltAngle);
    canvas.scale(1.0 - breath * 0.5, 1.0 + breath);

    final rootCol = Color(config.baseColor);
    final tipCol = Color(config.tipColor);
    final keyCol = Color(config.keyColor);

    // Outer fur tuft silhouette
    final strandCount = (72 + (config.furDensity * 64)).round();
    final furLenPx = baseR * (0.14 + config.furLength * 0.52);
    final furPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (size.width / 180) * (3.4 - config.clumping * 1.1);

    for (var i = 0; i < strandCount; i++) {
      final a = (i / strandCount) * 2 * math.pi;
      // Shape ears cleanly at upper left & upper right
      final earL = math.pow(math.max(0.0, math.cos(a + 2.15)), 8) * baseR * 0.32;
      final earR = math.pow(math.max(0.0, math.cos(a + 0.99)), 8) * baseR * 0.32;
      final pearX = 1.0 + 0.14 * math.max(0.0, math.sin(a));
      final rx = (baseR * pearX + earL + earR) * math.cos(a);
      final ry = (baseR * 0.94 + earL + earR) * math.sin(a);

      final swirl =
          math.sin(phase * (1.2 + config.windStrength * 0.5) + i * 0.45) *
              (3.0 * config.windStrength + 4.0 * config.curliness);

      final ox = rx + math.cos(a) * furLenPx + math.cos(a + 1.57) * swirl;
      final oy = ry + math.sin(a) * furLenPx + math.sin(a + 1.57) * swirl;

      furPaint.shader = LinearGradient(
        colors: [rootCol, tipCol],
      ).createShader(Rect.fromPoints(Offset(rx, ry), Offset(ox, oy)));
      canvas.drawLine(Offset(rx * 0.85, ry * 0.85), Offset(ox, oy), furPaint);
    }

    // Core plush body with Marschner-like root->tip & key lighting sheen
    final lightRad = config.lightAngle * math.pi / 180.0;
    final bodyRect = Rect.fromCenter(
      center: Offset.zero,
      width: baseR * 2.18,
      height: baseR * 1.94,
    );
    canvas.drawOval(
      bodyRect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(
            math.sin(lightRad) * 0.45,
            -0.35,
          ),
          radius: 0.95,
          colors: [
            Color.lerp(tipCol, keyCol, 0.25 * config.specular) ?? tipCol,
            tipCol,
            rootCol,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(bodyRect),
    );

    // Subtle rim glow
    if (config.rimIntensity > 0.1) {
      canvas.drawOval(
        bodyRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = keyCol.withValues(alpha: (0.28 * config.rimIntensity).clamp(0.0, 0.65))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }

    // Cheek blush ovals
    final blushPaint = Paint()
      ..color = const Color(0xFFFF5C93).withValues(
        alpha: mood == MochiMood.happy ? 0.62 : 0.42,
      )
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-baseR * 0.46, baseR * 0.10),
        width: baseR * 0.28,
        height: baseR * 0.16,
      ),
      blushPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(baseR * 0.46, baseR * 0.10),
        width: baseR * 0.28,
        height: baseR * 0.16,
      ),
      blushPaint,
    );

    // Glossy eyes with catchlights + blink/boop squint
    final blink = boopImpulse > 0.25 ? 0.2 : 1.0;
    final eyeR = baseR * 0.155;
    for (final side in [-1.0, 1.0]) {
      final ex = side * baseR * 0.28 + lookOffset.dx * 3.5;
      final ey = -baseR * 0.12 + lookOffset.dy * 2.5;
      canvas.save();
      canvas.translate(ex, ey);
      canvas.scale(1.0, blink);

      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: eyeR * 1.9, height: eyeR * 2.15),
        Paint()..color = const Color(0xFF120D1A),
      );
      canvas.drawCircle(
        Offset(-side * eyeR * 0.24, -eyeR * 0.28),
        eyeR * 0.34,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(side * eyeR * 0.26, eyeR * 0.28),
        eyeR * 0.16,
        Paint()..color = const Color(0xFFFFE4F2),
      );
      canvas.restore();
    }

    // Pink nose + expressive cat mouth
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(lookOffset.dx * 2, -baseR * 0.01),
        width: baseR * 0.14,
        height: baseR * 0.09,
      ),
      Paint()..color = const Color(0xFFFF94B8),
    );

    final mouthPaint = Paint()
      ..color = const Color(0xFF3A102E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, size.width * 0.014)
      ..strokeCap = StrokeCap.round;

    if (mood == MochiMood.speaking) {
      final openH = baseR * (0.06 + audioLevel * 0.12);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(lookOffset.dx * 2, baseR * 0.13),
          width: baseR * 0.16,
          height: openH,
        ),
        Paint()..color = const Color(0xFF3A102E),
      );
    } else {
      final mx = lookOffset.dx * 2;
      final my = baseR * 0.09;
      final mouthPath = Path()
        ..moveTo(mx - baseR * 0.11, my)
        ..quadraticBezierTo(mx - baseR * 0.055, my + baseR * 0.07, mx, my)
        ..quadraticBezierTo(mx + baseR * 0.055, my + baseR * 0.07, mx + baseR * 0.11, my);
      canvas.drawPath(mouthPath, mouthPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MochiPuffPainter oldDelegate) => true;
}
