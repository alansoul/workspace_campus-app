import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

/// Circular radial gauge widget matching pastel progress hero cards.
class RadialProgressRing extends StatelessWidget {
  const RadialProgressRing({
    super.key,
    required this.percentage,
    required this.centerTitle,
    this.centerSubtitle,
    this.size = 92,
    this.strokeWidth = 9,
    this.progressColor = const Color(0xFF7C69EF),
    this.trackColor = const Color(0x40FFFFFF),
    this.titleColor,
  });

  final double percentage; // 0..100
  final String centerTitle;
  final String? centerSubtitle;
  final double size;
  final double strokeWidth;
  final Color progressColor;
  final Color trackColor;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final normalized = (percentage / 100.0).clamp(0.0, 1.0);
    final resolvedTitleColor = titleColor ?? AppColors.textMain(context);

    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return SizedBox(
      width: size,
      height: size,
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: normalized),
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) {
            return CustomPaint(
              painter: _RadialRingPainter(
                progress: value,
                strokeWidth: strokeWidth,
                progressColor: progressColor,
                trackColor: trackColor,
              ),
              child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    centerTitle,
                    style: TextStyle(
                      fontSize: size * 0.22,
                      fontWeight: FontWeight.w800,
                      color: resolvedTitleColor,
                      height: 1.05,
                    ),
                  ),
                  if (centerSubtitle != null && centerSubtitle!.isNotEmpty)
                    Text(
                      centerSubtitle!,
                      style: TextStyle(
                        fontSize: size * 0.11,
                        fontWeight: FontWeight.w600,
                        color: resolvedTitleColor.withValues(alpha: 0.72),
                      ),
                    ),
                ],
              ),
            ),
          );
          },
        ),
      ),
    );
  }
}

class _RadialRingPainter extends CustomPainter {
  _RadialRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.progressColor,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color progressColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    final sweepAngle = 2 * math.pi * progress;
    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RadialRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.trackColor != trackColor;
}

class HatchedBarEntry {
  const HatchedBarEntry({
    required this.label,
    required this.value,
    this.tooltipText,
  });

  final String label;
  final double value;
  final String? tooltipText;
}

/// Diagonal-hatched pastel pill bar chart with dark active callout badge.
class HatchedBarChart extends StatelessWidget {
  const HatchedBarChart({
    super.key,
    required this.entries,
    required this.selectedIndex,
    this.onSelect,
    this.height = 148,
    this.activeColor = const Color(0xFFB388FF),
    this.barTintColor,
  });

  final List<HatchedBarEntry> entries;
  final int selectedIndex;
  final ValueChanged<int>? onSelect;
  final double height;
  final Color activeColor;
  final Color? barTintColor;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();

    final isDark = AppColors.isDark(context);
    final maxValue = entries.fold<double>(
      1,
      (prev, e) => e.value > prev ? e.value : prev,
    );
    final hatchColor = barTintColor ??
        (isDark ? const Color(0xFF334155) : const Color(0xFFD8D0EC));

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(entries.length, (i) {
          final item = entries[i];
          final active = i == selectedIndex;
          final ratio = item.value <= 0
              ? 0.16
              : (item.value / maxValue).clamp(0.22, 1.0);
          final maxBarH = math.max(24.0, height - 58);
          final barH = math.max(18.0, maxBarH * ratio);

          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSelect == null ? null : () => onSelect!(i),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (active && item.tooltipText != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.pastelHighlightInk(context),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.tooltipText!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        item.value.round().toString(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted(context),
                        ),
                      ),
                    ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    width: 28,
                    height: barH,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: CustomPaint(
                        painter: _HatchedPillPainter(
                          active: active,
                          activeColor: activeColor,
                          hatchColor: hatchColor,
                          surfaceColor: isDark
                              ? const Color(0xFF1B1D30)
                              : const Color(0xFFF6F2FC),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: active
                          ? AppColors.textMain(context)
                          : AppColors.textMuted(context),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _HatchedPillPainter extends CustomPainter {
  _HatchedPillPainter({
    required this.active,
    required this.activeColor,
    required this.hatchColor,
    required this.surfaceColor,
  });

  final bool active;
  final Color activeColor;
  final Color hatchColor;
  final Color surfaceColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (active) {
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [activeColor, activeColor.withValues(alpha: 0.72)],
        ).createShader(rect);
      canvas.drawRect(rect, paint);
      return;
    }

    canvas.drawRect(rect, Paint()..color = surfaceColor);
    final stripe = Paint()
      ..color = hatchColor
      ..strokeWidth = 2.0;

    for (double y = -size.width; y < size.height + size.width; y += 6.5) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y + size.width),
        stripe,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HatchedPillPainter oldDelegate) =>
      oldDelegate.active != active ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.hatchColor != hatchColor;
}

/// Smooth wave sparkline curve inspired by the financial/health summary cards.
class WaveSparkline extends StatelessWidget {
  const WaveSparkline({
    super.key,
    required this.values,
    this.lineColor = const Color(0xFF7C69EF),
    this.height = 54,
  });

  final List<double> values;
  final Color lineColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final points = values.isEmpty ? [0.4, 0.7, 0.5, 0.85, 0.65, 0.9] : values;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _WaveSparklinePainter(values: points, lineColor: lineColor),
      ),
    );
  }
}

class _WaveSparklinePainter extends CustomPainter {
  _WaveSparklinePainter({required this.values, required this.lineColor});

  final List<double> values;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = math.max(1e-3, maxV - minV);

    final pts = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = (values[i] - minV) / span;
      final y = size.height - (norm * (size.height - 14) + 7);
      pts.add(Offset(x, y));
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.25),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fillPaint);

    final stroke = Paint()
      ..color = lineColor
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, stroke);

    final last = pts.last;
    canvas.drawCircle(last, 4.5, Paint()..color = Colors.white);
    canvas.drawCircle(last, 3.0, Paint()..color = lineColor);
  }

  @override
  bool shouldRepaint(covariant _WaveSparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.lineColor != lineColor;
}

/// 2x2 Pastel Bento feature tile matching Image 1 & 6 aesthetics.
class PastelBentoTile extends StatelessWidget {
  const PastelBentoTile({
    super.key,
    required this.title,
    required this.metric,
    required this.subtitle,
    required this.backgroundColor,
    required this.icon,
    required this.iconColor,
    required this.actionLabel,
    required this.onTap,
  });

  final String title;
  final String metric;
  final String subtitle;
  final Color backgroundColor;
  final IconData icon;
  final Color iconColor;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final textMain = AppColors.textMain(context);
    final muted = textMain.withValues(alpha: 0.72);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -18,
                bottom: -18,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: isDark ? 0.05 : 0.28),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.8,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: textMain,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : Colors.white.withValues(alpha: 0.88),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: 16, color: iconColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    metric,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: textMain,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(
                        actionLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: textMain,
                        ),
                      ),
                      const Spacer(),
                      Icon(Icons.arrow_forward_rounded, size: 16, color: textMain),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DockNavItem {
  const DockNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Floating rounded pill bottom dock with raised pastel '+' quick-create button.
class FloatingPastelDock extends StatelessWidget {
  const FloatingPastelDock({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelect,
    this.onCenterAction,
  });

  final List<DockNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback? onCenterAction;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final dockBg = isDark ? const Color(0xFF17192C) : Colors.white;
    final activeBg = AppColors.pastelHighlightInk(context);
    final mid = (items.length / 2).floor();

    final children = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      if (onCenterAction != null && i == mid) {
        children.add(
          GestureDetector(
            onTap: onCenterAction,
            child: Tooltip(
              message: 'Quick Create',
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFC4B5FD), Color(0xFFF9A8D4)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFA78BFA).withValues(alpha: 0.4),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(Icons.add_rounded, color: Color(0xFF1A192E), size: 24),
              ),
            ),
          ),
        );
      }

      final item = items[i];
      final selected = i == currentIndex;
      children.add(
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(i),
          child: Semantics(
            label: item.label,
            selected: selected,
            button: true,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: EdgeInsets.symmetric(
                horizontal: selected ? 14 : 11,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: selected ? activeBg : Colors.transparent,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                selected ? item.activeIcon : item.icon,
                size: 21,
                color: selected
                    ? Colors.white
                    : AppColors.textMuted(context),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.bg(context).withValues(alpha: 0.0),
            AppColors.bg(context).withValues(alpha: 0.88),
            AppColors.bg(context),
          ],
          stops: const [0.0, 0.38, 1.0],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
        child: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: dockBg,
              borderRadius: BorderRadius.circular(34),
              border: Border.all(color: AppColors.cardBorder(context)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}
