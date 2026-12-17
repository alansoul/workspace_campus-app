// ============================================================================
// pastel_bento_widgets.dart
// Purpose: Reusable pastel Bento UI widgets including radial progress gauge,
//   hatched bar chart, wave sparkline, bento metric tile, and floating dock.
// Role in app: Shared presentation components in `shared/widgets/` powering
//   the mobile dashboard shell, attendance/grade summaries, and bottom dock.
// ============================================================================

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

/// Circular radial gauge widget matching pastel progress hero cards.
class RadialProgressRing extends StatelessWidget {
  /// Creates an animated `RadialProgressRing` indicator.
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

  /// Completion percentage on a `0..100` scale.
  final double percentage; // 0..100

  /// Primary text rendered at the center of the ring (for example, `'88%'`).
  final String centerTitle;

  /// Optional smaller caption rendered beneath `centerTitle`.
  final String? centerSubtitle;

  /// Outer width and height of the square gauge in logical pixels.
  final double size;

  /// Thickness of both the background track and active progress arc.
  final double strokeWidth;

  /// Foreground stroke color for the filled progress arc.
  final Color progressColor;

  /// Background stroke color for the unfilled full-circle track.
  final Color trackColor;

  /// Optional color override for `centerTitle` and `centerSubtitle`.
  final Color? titleColor;

  /// Builds the tweened `CustomPaint` ring honoring reduced-motion settings.
  @override
  Widget build(BuildContext context) {
    // Clamp input percentage into a safe 0.0..1.0 sweep ratio.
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

/// CustomPainter drawing the circular track and clockwise progress arc.
class _RadialRingPainter extends CustomPainter {
  /// Creates a `_RadialRingPainter` for a normalized `progress` (`0.0..1.0`).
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

  /// Paints the full background track circle and rounded progress arc from 12 o'clock.
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    // Draw full 360-degree track ring first.
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    // Draw active arc clockwise starting from top (-pi / 2).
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

  /// Repaints when progress or ring stroke colors change.
  @override
  bool shouldRepaint(covariant _RadialRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.trackColor != trackColor;
}

/// Single bar entry plotted by `HatchedBarChart`.
class HatchedBarEntry {
  /// Creates a `HatchedBarEntry` with axis `label`, `value`, and optional `tooltipText`.
  const HatchedBarEntry({
    required this.label,
    required this.value,
    this.tooltipText,
  });

  /// Short X-axis label displayed beneath the pill bar.
  final String label;

  /// Numeric height value relative to the largest entry in the series.
  final double value;

  /// Optional callout badge label shown when this bar is selected.
  final String? tooltipText;
}

/// Diagonal-hatched pastel pill bar chart with dark active callout badge.
class HatchedBarChart extends StatelessWidget {
  /// Creates a `HatchedBarChart`.
  const HatchedBarChart({
    super.key,
    required this.entries,
    required this.selectedIndex,
    this.onSelect,
    this.height = 148,
    this.activeColor = const Color(0xFFB388FF),
    this.barTintColor,
  });

  /// Ordered bar entries rendered across the horizontal row.
  final List<HatchedBarEntry> entries;

  /// Index of the currently highlighted/active bar.
  final int selectedIndex;

  /// Optional tap callback invoked with the tapped bar index.
  final ValueChanged<int>? onSelect;

  /// Total widget height including value callout, pill bars, and bottom labels.
  final double height;

  /// Solid gradient accent color applied to the active bar.
  final Color activeColor;

  /// Optional diagonal stripe color for inactive bars.
  final Color? barTintColor;

  /// Builds the row of interactive hatched/solid pill bars and callout pills.
  @override
  Widget build(BuildContext context) {
    // Collapse gracefully when no entries are provided.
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
          // Enforce minimum visual height floors so zero/tiny bars stay tappable.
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
                  // Active bar shows dark tooltip pill when provided; inactive shows rounded value.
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
                  // Animated pill bar switching between diagonal hatch and solid gradient.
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

/// CustomPainter filling a bar pill with either an active gradient or 45-degree stripes.
class _HatchedPillPainter extends CustomPainter {
  /// Creates a `_HatchedPillPainter` for a single bar pill.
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

  /// Paints the active gradient fill or inactive diagonal stripe pattern.
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Selected bar uses a solid top-to-bottom accent gradient.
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

    // Inactive bars draw a pastel base plus repeating 45-degree diagonal stripes.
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

  /// Repaints when active selection or stripe/accent colors change.
  @override
  bool shouldRepaint(covariant _HatchedPillPainter oldDelegate) =>
      oldDelegate.active != active ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.hatchColor != hatchColor;
}

/// Smooth wave sparkline curve inspired by the financial/health summary cards.
class WaveSparkline extends StatelessWidget {
  /// Creates a `WaveSparkline` mini trend chart.
  const WaveSparkline({
    super.key,
    required this.values,
    this.lineColor = const Color(0xFF7C69EF),
    this.height = 54,
  });

  /// Series of Y values rendered left-to-right; uses a sample wave if empty.
  final List<double> values;

  /// Stroke and top-fill gradient color for the sparkline curve.
  final Color lineColor;

  /// Height of the sparkline canvas in logical pixels.
  final double height;

  /// Builds the sparkline `CustomPaint` with placeholder values when `values` is empty.
  @override
  Widget build(BuildContext context) {
    // Fall back to a gentle placeholder wave so empty cards retain visual rhythm.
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

/// CustomPainter drawing a smooth midpoint-Bezier sparkline, fill, and end dot.
class _WaveSparklinePainter extends CustomPainter {
  /// Creates a `_WaveSparklinePainter` for `values` and `lineColor`.
  _WaveSparklinePainter({required this.values, required this.lineColor});

  final List<double> values;
  final Color lineColor;

  /// Normalizes `values` vertically and draws the smooth S-curve sparkline.
  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    // Compute min-max range with a small floor to prevent divide-by-zero on flat data.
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

    // Connect consecutive points with horizontal midpoint cubic Bezier S-curves.
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    // Paint soft top-to-bottom translucent gradient beneath the curve.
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

    // Highlight the rightmost (latest) point with a white-haloed dot.
    final last = pts.last;
    canvas.drawCircle(last, 4.5, Paint()..color = Colors.white);
    canvas.drawCircle(last, 3.0, Paint()..color = lineColor);
  }

  /// Repaints when the series list or line color changes.
  @override
  bool shouldRepaint(covariant _WaveSparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.lineColor != lineColor;
}

/// 2x2 Pastel Bento feature tile matching Image 1 & 6 aesthetics.
class PastelBentoTile extends StatelessWidget {
  /// Creates a tappable `PastelBentoTile` summary card.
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

  /// Feature title shown in the top-left corner of the tile.
  final String title;

  /// Bold primary KPI or status text displayed in the middle of the tile.
  final String metric;

  /// Supporting context line shown beneath `metric`.
  final String subtitle;

  /// Pastel fill color (or dark-surface equivalent) for the card container.
  final Color backgroundColor;

  /// Icon rendered inside the top-right circular badge.
  final IconData icon;

  /// Tint color applied to `icon`.
  final Color iconColor;

  /// Call-to-action label shown in the bottom row beside the forward arrow.
  final String actionLabel;

  /// Callback invoked when the tile is tapped.
  final VoidCallback onTap;

  /// Builds the pastel Bento card with decorative watermark bubble and footer CTA.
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
              // Subtle translucent corner bubble for soft Bento card depth.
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
                  // Header row: feature title and circular icon pill.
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
                  // Hero metric readout and supporting subtitle.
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
                  // Footer CTA link with trailing forward arrow.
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

/// Destination metadata item rendered inside `FloatingPastelDock`.
class DockNavItem {
  /// Creates a `DockNavItem` for a bottom navigation destination.
  const DockNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  /// Outlined/unselected icon displayed when this destination is inactive.
  final IconData icon;

  /// Filled/emphasized icon displayed when this destination is selected.
  final IconData activeIcon;

  /// Accessibility label exposed via `Semantics` for screen readers.
  final String label;
}

/// Floating rounded pill bottom dock with raised pastel '+' quick-create button.
class FloatingPastelDock extends StatelessWidget {
  /// Creates a `FloatingPastelDock` navigation bar.
  const FloatingPastelDock({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelect,
    this.onCenterAction,
  });

  /// Navigation destinations arranged evenly along the pill dock.
  final List<DockNavItem> items;

  /// Index of the currently active destination in `items`.
  final int currentIndex;

  /// Called with the destination index when a tab icon is tapped.
  final ValueChanged<int> onSelect;

  /// Optional callback enabling the center pastel `+` Quick Create button.
  final VoidCallback? onCenterAction;

  /// Builds the scrim-backed floating pill dock with optional center action button.
  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final dockBg = isDark ? const Color(0xFF17192C) : Colors.white;
    final activeBg = AppColors.pastelHighlightInk(context);
    // Insert the optional Quick Create '+' button at the horizontal midpoint.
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
      // Wrap each icon tab in Semantics so screen readers announce label & selection.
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

    // Soft vertical fade scrim blends scrollable content behind the floating dock.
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
