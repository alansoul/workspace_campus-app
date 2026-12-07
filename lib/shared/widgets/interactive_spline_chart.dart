import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class SplineDataPoint {
  const SplineDataPoint({
    required this.label,
    required this.value,
    required this.displayValue,
    this.meta,
  });

  final String label;
  final double value;
  final String displayValue;
  final String? meta;
}

/// GPU-accelerated 60/120fps Interactive Smooth Bezier Area + Pillar Bar Chart.
/// Wrapped in RepaintBoundary with pointer hover + touch drag scrubbing.
class InteractiveSplineChart extends StatefulWidget {
  const InteractiveSplineChart({
    super.key,
    required this.title,
    required this.points,
    required this.accentColor,
    this.subtitle,
    this.thresholdValue,
    this.thresholdLabel,
    this.maxValueOverride,
    this.height = 172,
  });

  final String title;
  final String? subtitle;
  final List<SplineDataPoint> points;
  final Color accentColor;
  final double? thresholdValue;
  final String? thresholdLabel;
  final double? maxValueOverride;
  final double height;

  @override
  State<InteractiveSplineChart> createState() => _InteractiveSplineChartState();
}

class _InteractiveSplineChartState extends State<InteractiveSplineChart> {
  bool _barMode = false;
  late int _activeIdx;

  @override
  void initState() {
    super.initState();
    _activeIdx = widget.points.isEmpty ? 0 : widget.points.length - 1;
  }

  @override
  void didUpdateWidget(covariant InteractiveSplineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_activeIdx >= widget.points.length && widget.points.isNotEmpty) {
      _activeIdx = widget.points.length - 1;
    }
  }

  void _updateIndexFromDx(double dx, double width) {
    if (widget.points.length <= 1 || width <= 0) return;
    const padX = 20.0;
    final usable = (width - padX * 2).clamp(1.0, double.infinity);
    final ratio = ((dx - padX) / usable).clamp(0.0, 1.0);
    final idx = (ratio * (widget.points.length - 1)).round();
    if (idx != _activeIdx) {
      setState(() => _activeIdx = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final card = isDark ? const Color(0xFF111827) : Colors.white;
    final border =
        isDark ? Colors.white.withValues(alpha: 0.10) : AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final pts = widget.points.isNotEmpty
        ? widget.points
        : const [SplineDataPoint(label: 'Now', value: 0, displayValue: '0')];
    final safeIdx = _activeIdx.clamp(0, pts.length - 1);
    final active = pts[safeIdx];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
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
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                    if (widget.subtitle != null)
                      Text(
                        widget.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: textMuted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _modeBtn(
                      selected: !_barMode,
                      icon: Icons.show_chart_rounded,
                      onTap: () => setState(() => _barMode = false),
                    ),
                    _modeBtn(
                      selected: _barMode,
                      icon: Icons.bar_chart_rounded,
                      onTap: () => setState(() => _barMode = true),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: widget.accentColor.withValues(alpha: isDark ? 0.18 : 0.11),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: widget.accentColor.withValues(alpha: 0.30),
              ),
            ),
            child: Text(
              '${active.label}: ${active.displayValue}${active.meta != null && active.meta!.isNotEmpty ? ' · ${active.meta}' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : widget.accentColor,
              ),
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (ctx, constraints) {
              final w = constraints.maxWidth;
              return MouseRegion(
                onHover: (e) => _updateIndexFromDx(e.localPosition.dx, w),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _updateIndexFromDx(d.localPosition.dx, w),
                  onHorizontalDragUpdate: (d) =>
                      _updateIndexFromDx(d.localPosition.dx, w),
                  child: RepaintBoundary(
                    child: SizedBox(
                      height: widget.height,
                      width: w,
                      child: CustomPaint(
                        painter: _SplineChartPainter(
                          points: pts,
                          activeIndex: safeIdx,
                          accentColor: widget.accentColor,
                          isDark: isDark,
                          barMode: _barMode,
                          thresholdValue: widget.thresholdValue,
                          thresholdLabel: widget.thresholdLabel,
                          maxValueOverride: widget.maxValueOverride,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _modeBtn({
    required bool selected,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: selected ? widget.accentColor : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 14,
          color: selected ? Colors.white : AppColors.textMuted(context),
        ),
      ),
    );
  }
}

class _SplineChartPainter extends CustomPainter {
  const _SplineChartPainter({
    required this.points,
    required this.activeIndex,
    required this.accentColor,
    required this.isDark,
    required this.barMode,
    this.thresholdValue,
    this.thresholdLabel,
    this.maxValueOverride,
  });

  final List<SplineDataPoint> points;
  final int activeIndex;
  final Color accentColor;
  final bool isDark;
  final bool barMode;
  final double? thresholdValue;
  final String? thresholdLabel;
  final double? maxValueOverride;

  @override
  void paint(Canvas canvas, Size size) {
    const padX = 20.0;
    const padTop = 14.0;
    const padBottom = 24.0;
    final plotW = (size.width - padX * 2).clamp(1.0, double.infinity);
    final plotH = (size.height - padTop - padBottom).clamp(1.0, double.infinity);
    final baseY = padTop + plotH;

    double maxVal = maxValueOverride ?? 0;
    if (thresholdValue != null && thresholdValue! > maxVal) {
      maxVal = thresholdValue!;
    }
    for (final p in points) {
      if (p.value > maxVal) maxVal = p.value;
    }
    if (maxVal <= 0) maxVal = 1;

    // Grid lines
    final gridPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (final r in const [0.25, 0.5, 0.75, 1.0]) {
      final gy = baseY - r * plotH;
      canvas.drawLine(Offset(padX, gy), Offset(size.width - padX, gy), gridPaint);
    }

    // Optional threshold line
    if (thresholdValue != null) {
      final ty = baseY - (thresholdValue! / maxVal).clamp(0.0, 1.0) * plotH;
      final dashPaint = Paint()
        ..color = const Color(0xFFF59E0B)
        ..strokeWidth = 1.4;
      double x = padX;
      while (x < size.width - padX) {
        canvas.drawLine(
          Offset(x, ty),
          Offset((x + 6).clamp(padX, size.width - padX), ty),
          dashPaint,
        );
        x += 11;
      }
      if (thresholdLabel != null && thresholdLabel!.isNotEmpty) {
        final tp = TextPainter(
          text: TextSpan(
            text: thresholdLabel,
            style: const TextStyle(
              color: Color(0xFFF59E0B),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(size.width - padX - tp.width, ty - 13));
      }
    }

    final offsets = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? size.width / 2
          : padX + (i / (points.length - 1)) * plotW;
      final y = baseY - (points[i].value / maxVal).clamp(0.0, 1.0) * plotH;
      offsets.add(Offset(x, y));
    }

    if (barMode) {
      final barW = (plotW / points.length - 10).clamp(12.0, 30.0);
      for (int i = 0; i < offsets.length; i++) {
        final active = i == activeIndex;
        final o = offsets[i];
        final barH = (baseY - o.dy).clamp(points[i].value > 0 ? 6.0 : 3.0, plotH);
        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(o.dx - barW / 2, baseY - barH, barW, barH),
          const Radius.circular(7),
        );
        final paint = Paint()
          ..color = accentColor.withValues(
            alpha: active ? 1.0 : (points[i].value > 0 ? 0.48 : 0.16),
          );
        canvas.drawRRect(rrect, paint);
      }
    } else if (offsets.isNotEmpty) {
      final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (int i = 0; i < offsets.length - 1; i++) {
        final p0 = offsets[i > 0 ? i - 1 : 0];
        final p1 = offsets[i];
        final p2 = offsets[i + 1];
        final p3 = offsets[i + 2 < offsets.length ? i + 2 : offsets.length - 1];
        final cp1 = Offset(
          p1.dx + (p2.dx - p0.dx) / 6,
          (p1.dy + (p2.dy - p0.dy) / 6).clamp(padTop, baseY),
        );
        final cp2 = Offset(
          p2.dx - (p3.dx - p1.dx) / 6,
          (p2.dy - (p3.dy - p1.dy) / 6).clamp(padTop, baseY),
        );
        linePath.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
      }

      final areaPath = Path.from(linePath)
        ..lineTo(offsets.last.dx, baseY)
        ..lineTo(offsets.first.dx, baseY)
        ..close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accentColor.withValues(alpha: isDark ? 0.36 : 0.28),
            accentColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, padTop, size.width, plotH));
      canvas.drawPath(areaPath, areaPaint);

      final strokePaint = Paint()
        ..color = accentColor
        ..strokeWidth = 2.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(linePath, strokePaint);

      // Vertical scrub crosshair + active point halo
      final act = offsets[activeIndex];
      canvas.drawLine(
        Offset(act.dx, padTop),
        Offset(act.dx, baseY),
        Paint()
          ..color = accentColor.withValues(alpha: 0.35)
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(
        act,
        9,
        Paint()..color = accentColor.withValues(alpha: 0.20),
      );
      for (int i = 0; i < offsets.length; i++) {
        final isAct = i == activeIndex;
        canvas.drawCircle(
          offsets[i],
          isAct ? 5.0 : 3.2,
          Paint()..color = isAct ? accentColor : Colors.white,
        );
        canvas.drawCircle(
          offsets[i],
          isAct ? 5.0 : 3.2,
          Paint()
            ..color = accentColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    // X labels
    for (int i = 0; i < offsets.length; i++) {
      final isAct = i == activeIndex;
      final tp = TextPainter(
        text: TextSpan(
          text: points[i].label,
          style: TextStyle(
            color: isAct
                ? (isDark ? Colors.white : const Color(0xFF0F172A))
                : (isDark
                    ? Colors.white.withValues(alpha: 0.50)
                    : const Color(0xFF64748B)),
            fontSize: 10,
            fontWeight: isAct ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          (offsets[i].dx - tp.width / 2).clamp(2.0, size.width - tp.width - 2.0),
          size.height - 16,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SplineChartPainter oldDelegate) {
    return oldDelegate.activeIndex != activeIndex ||
        oldDelegate.barMode != barMode ||
        oldDelegate.isDark != isDark ||
        oldDelegate.points != points;
  }
}
