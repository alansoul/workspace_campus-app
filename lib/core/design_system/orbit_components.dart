import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'orbit_tokens.dart';

enum OrbitSemanticTone {
  neutral,
  indigo,
  blue,
  success,
  warning,
  error,
  lime,
  coral,
}

/// Precision geometric Northstar Orbit brand mark.
class OrbitLogoMark extends StatelessWidget {
  const OrbitLogoMark({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return Semantics(
      label: 'Northstar Orbit',
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: _OrbitLogoPainter(
            bg: t.primary,
            node: t.limeAccent,
          ),
        ),
      ),
    );
  }
}

class _OrbitLogoPainter extends CustomPainter {
  const _OrbitLogoPainter({required this.bg, required this.node});
  final Color bg;
  final Color node;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.width * 0.28);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = bg,
    );

    final center = Offset(size.width / 2, size.height / 2);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-28 * math.pi / 180);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.72,
        height: size.height * 0.34,
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.048,
    );
    canvas.restore();

    canvas.drawCircle(
      Offset(size.width * 0.76, size.height * 0.30),
      size.width * 0.068,
      Paint()..color = node,
    );

    final star = Path();
    final arm = size.width * 0.25;
    final waist = size.width * 0.072;
    star.moveTo(center.dx, center.dy - arm);
    star.lineTo(center.dx + waist, center.dy - waist);
    star.lineTo(center.dx + arm, center.dy);
    star.lineTo(center.dx + waist, center.dy + waist);
    star.lineTo(center.dx, center.dy + arm);
    star.lineTo(center.dx - waist, center.dy + waist);
    star.lineTo(center.dx - arm, center.dy);
    star.lineTo(center.dx - waist, center.dy - waist);
    star.close();
    canvas.drawPath(star, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _OrbitLogoPainter oldDelegate) =>
      oldDelegate.bg != bg || oldDelegate.node != node;
}

/// Border-first card container with optional hover accent and subtle elevation.
class OrbitSurfaceCard extends StatefulWidget {
  const OrbitSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(OrbitSpacing.md),
    this.radius = OrbitRadius.lg,
    this.subtle = false,
    this.selected = false,
    this.accentBorderColor,
    this.onTap,
    this.onSecondaryTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool subtle;
  final bool selected;
  final Color? accentBorderColor;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onSecondaryTap;

  @override
  State<OrbitSurfaceCard> createState() => _OrbitSurfaceCardState();
}

class _OrbitSurfaceCardState extends State<OrbitSurfaceCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final bg = widget.subtle ? t.surfaceSecondary : t.surface;
    final borderColor = widget.selected
        ? (widget.accentBorderColor ?? t.primary)
        : (_hovered && widget.onTap != null
            ? t.primary.withValues(alpha: 0.45)
            : (widget.accentBorderColor ?? t.border));

    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: borderColor,
          width: widget.selected ? 1.5 : 1.0,
        ),
      ),
      child: widget.child,
    );

    if (widget.onTap == null && widget.onSecondaryTap == null) return card;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onSecondaryTapDown: widget.onSecondaryTap,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(widget.radius),
            onTap: widget.onTap,
            child: card,
          ),
        ),
      ),
    );
  }
}

/// Semantic pill badge that pairs color with an optional non-color icon or dot.
class OrbitBadgePill extends StatelessWidget {
  const OrbitBadgePill({
    super.key,
    required this.label,
    this.tone = OrbitSemanticTone.neutral,
    this.icon,
    this.showDot = false,
  });

  final String label;
  final OrbitSemanticTone tone;
  final IconData? icon;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final dark = t.isDark;
    final (bg, fg, border) = switch (tone) {
      OrbitSemanticTone.indigo => (
          t.primarySoft,
          dark ? const Color(0xFFB4ACFF) : OrbitColors.indigo,
          t.primary.withValues(alpha: 0.28),
        ),
      OrbitSemanticTone.blue => (
          OrbitColors.blue.withValues(alpha: 0.12),
          dark ? const Color(0xFF93B8FF) : const Color(0xFF2860D2),
          OrbitColors.blue.withValues(alpha: 0.28),
        ),
      OrbitSemanticTone.success => (
          OrbitColors.success.withValues(alpha: 0.12),
          dark ? const Color(0xFF63D5AF) : const Color(0xFF176B50),
          OrbitColors.success.withValues(alpha: 0.28),
        ),
      OrbitSemanticTone.warning => (
          OrbitColors.warning.withValues(alpha: 0.14),
          dark ? const Color(0xFFF3BA6B) : const Color(0xFF9A6014),
          OrbitColors.warning.withValues(alpha: 0.30),
        ),
      OrbitSemanticTone.error => (
          OrbitColors.error.withValues(alpha: 0.12),
          dark ? const Color(0xFFFF93A3) : const Color(0xFFB63749),
          OrbitColors.error.withValues(alpha: 0.30),
        ),
      OrbitSemanticTone.lime => (
          OrbitColors.lime.withValues(alpha: dark ? 0.20 : 0.42),
          dark ? OrbitColors.lime : OrbitColors.primaryInk,
          const Color(0xFFA2CA35).withValues(alpha: 0.45),
        ),
      OrbitSemanticTone.coral => (
          OrbitColors.coral.withValues(alpha: 0.16),
          dark ? const Color(0xFFFFAA99) : const Color(0xFFB33E29),
          OrbitColors.coral.withValues(alpha: 0.36),
        ),
      OrbitSemanticTone.neutral => (
          t.surfaceSecondary,
          t.textSecondary,
          t.border,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(OrbitRadius.pill),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.5, color: fg),
            const SizedBox(width: 5),
          ] else if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: fg,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Consistent section header with optional right-side CTA.
class OrbitSectionHeader extends StatelessWidget {
  const OrbitSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: OrbitTypography.sectionTitle(context),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: OrbitTypography.secondary(context),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: OrbitSpacing.sm),
          trailing!,
        ],
      ],
    );
  }
}

/// KPI / Summary metric tile using tabular figures for crisp horizontal alignment.
class OrbitMetricCard extends StatelessWidget {
  const OrbitMetricCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon,
    this.tone = OrbitSemanticTone.indigo,
    this.onTap,
  });

  final String label;
  final String value;
  final String? hint;
  final IconData? icon;
  final OrbitSemanticTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final iconColor = switch (tone) {
      OrbitSemanticTone.success => t.success,
      OrbitSemanticTone.warning => t.warning,
      OrbitSemanticTone.error => t.error,
      OrbitSemanticTone.blue => t.secondaryBlue,
      OrbitSemanticTone.coral => t.coralAccent,
      OrbitSemanticTone.lime => t.isDark ? t.limeAccent : OrbitColors.primaryInk,
      OrbitSemanticTone.neutral => t.textSecondary,
      OrbitSemanticTone.indigo => t.primary,
    };

    return OrbitSurfaceCard(
      padding: const EdgeInsets.all(OrbitSpacing.md),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OrbitTypography.meta(context),
                ),
              ),
              if (icon != null)
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: t.isDark ? 0.18 : 0.10),
                    borderRadius: BorderRadius.circular(OrbitRadius.sm),
                  ),
                  child: Icon(icon, size: 16, color: iconColor),
                ),
            ],
          ),
          const SizedBox(height: OrbitSpacing.xs),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: OrbitTypography.figure(context, size: 22),
          ),
          if (hint != null && hint!.isNotEmpty) ...[
            const SizedBox(height: OrbitSpacing.xxs),
            Text(
              hint!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OrbitTypography.meta(context, color: t.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

/// Clean single-row horizontal filter bar with minimum 40px touch target and crisp active state.
class OrbitFilterBar extends StatelessWidget {
  const OrbitFilterBar({
    super.key,
    required this.items,
    required this.selectedKey,
    required this.onSelected,
    this.trailing,
  });

  final List<({String key, String label, IconData? icon})> items;
  final String selectedKey;
  final ValueChanged<String> onSelected;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var index = 0; index < items.length; index++) ...[
                    if (index > 0) const SizedBox(width: OrbitSpacing.xs),
                    Builder(
                      builder: (context) {
                        final item = items[index];
                        final active = item.key == selectedKey;
                        return Semantics(
                          button: true,
                          selected: active,
                          label: item.label,
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                OrbitRadius.pill,
                              ),
                              onTap: () => onSelected(item.key),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                constraints: const BoxConstraints(minHeight: 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: OrbitSpacing.sm,
                                  vertical: OrbitSpacing.xs,
                                ),
                                decoration: BoxDecoration(
                                  color: active ? t.primary : t.surface,
                                  borderRadius: BorderRadius.circular(
                                    OrbitRadius.pill,
                                  ),
                                  border: Border.all(
                                    color: active ? t.primary : t.border,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (item.icon != null) ...[
                                      Icon(
                                        item.icon,
                                        size: 14,
                                        color: active
                                            ? Colors.white
                                            : t.textSecondary,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Text(
                                      item.label,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: active
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: active
                                            ? Colors.white
                                            : t.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: OrbitSpacing.xs),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Clean segmented control for binary or compact 2-4 choice switches.
class OrbitSegmentedTabs<T> extends StatelessWidget {
  const OrbitSegmentedTabs({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
  });

  final List<({T value, String label, IconData? icon})> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.surfaceSecondary,
        borderRadius: BorderRadius.circular(OrbitRadius.md),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: items.map((item) {
          final active = item.value == selectedValue;
          return Expanded(
            child: Semantics(
              button: true,
              selected: active,
              label: item.label,
              child: InkWell(
                borderRadius: BorderRadius.circular(OrbitRadius.sm),
                onTap: () => onChanged(item.value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  constraints: const BoxConstraints(minHeight: 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: OrbitSpacing.xs,
                    vertical: OrbitSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: active ? t.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(OrbitRadius.sm),
                    border: active ? Border.all(color: t.border) : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (item.icon != null) ...[
                        Icon(
                          item.icon,
                          size: 14,
                          color: active ? t.primary : t.textSecondary,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                active ? FontWeight.w600 : FontWeight.w500,
                            color: active ? t.textPrimary : t.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Honest empty state with optional clear action button.
class OrbitEmptyState extends StatelessWidget {
  const OrbitEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return OrbitSurfaceCard(
      padding: const EdgeInsets.symmetric(
        horizontal: OrbitSpacing.xl,
        vertical: OrbitSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: t.primarySoft,
              borderRadius: BorderRadius.circular(OrbitRadius.md),
            ),
            child: Icon(icon, size: 22, color: t.primary),
          ),
          const SizedBox(height: OrbitSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: OrbitTypography.cardTitle(context),
          ),
          const SizedBox(height: OrbitSpacing.xxs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: OrbitTypography.secondary(context),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: OrbitSpacing.md),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Recoverable error banner with explicit retry trigger.
class OrbitErrorBanner extends StatelessWidget {
  const OrbitErrorBanner({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: OrbitSpacing.md,
        vertical: OrbitSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: t.error.withValues(alpha: t.isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(OrbitRadius.md),
        border: Border.all(color: t.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: t.error),
          const SizedBox(width: OrbitSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: OrbitTypography.secondary(context, color: t.textPrimary),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }
}

/// Deterministic progress bar used in attendance, courses, and milestones.
class OrbitProgressBar extends StatelessWidget {
  const OrbitProgressBar({
    super.key,
    required this.value,
    this.color,
    this.height = 6,
  });

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final clamped = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(OrbitRadius.pill),
      child: LinearProgressIndicator(
        value: clamped,
        minHeight: height,
        backgroundColor: t.surfaceSecondary,
        color: color ?? t.primary,
      ),
    );
  }
}

/// Lightweight skeleton block with zero heavy shaders.
class OrbitLoadingState extends StatelessWidget {
  const OrbitLoadingState({super.key, this.lines = 3});
  final int lines;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: List.generate(lines, (index) {
        return Container(
          height: index == 0 ? 96 : 76,
          margin: const EdgeInsets.only(bottom: OrbitSpacing.sm),
          padding: const EdgeInsets.all(OrbitSpacing.md),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(OrbitRadius.lg),
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 140,
                height: 12,
                decoration: BoxDecoration(
                  color: t.surfaceSecondary,
                  borderRadius: BorderRadius.circular(OrbitRadius.xs),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                height: 10,
                decoration: BoxDecoration(
                  color: t.surfaceSecondary,
                  borderRadius: BorderRadius.circular(OrbitRadius.xs),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// Opens a centered dialog on Windows Desktop (`>= 900px`) or a draggable/safe modal sheet on Android.
Future<T?> showOrbitAdaptiveModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double desktopMaxWidth = 560,
}) {
  if (OrbitBreakpoints.isDesktop(context)) {
    return showDialog<T>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(OrbitSpacing.xl),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: desktopMaxWidth, maxHeight: 720),
          child: builder(ctx),
        ),
      ),
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: builder,
  );
}
