import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/orbit_theme.dart';

enum OrbitTone {
  neutral,
  indigo,
  blue,
  success,
  warning,
  error,
  citrus,
  coral,
}

class OrbitMark extends StatelessWidget {
  const OrbitMark({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _OrbitMarkPainter(
        primary: OrbitPalette.primary(context),
      ),
    );
  }
}

class _OrbitMarkPainter extends CustomPainter {
  const _OrbitMarkPainter({required this.primary});
  final Color primary;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.width * 0.28);
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, r),
      Paint()..color = primary,
    );

    final center = Offset(size.width / 2, size.height / 2);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-28 * math.pi / 180);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.72,
        height: size.height * 0.36,
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.045,
    );
    canvas.restore();

    // Citrus orbital node
    canvas.drawCircle(
      Offset(size.width * 0.76, size.height * 0.31),
      size.width * 0.068,
      Paint()..color = OrbitPalette.citrus,
    );

    // Precision four-point Northstar center
    final star = Path();
    final arm = size.width * 0.26;
    final waist = size.width * 0.07;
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
  bool shouldRepaint(covariant _OrbitMarkPainter oldDelegate) =>
      oldDelegate.primary != primary;
}

class OrbitCard extends StatelessWidget {
  const OrbitCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.elevated = false,
    this.subtle = false,
    this.radius = 18,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool elevated;
  final bool subtle;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = subtle
        ? OrbitPalette.surface2(context)
        : elevated
            ? OrbitPalette.elevated(context)
            : OrbitPalette.surface(context);
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: OrbitPalette.border(context)),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: OrbitPalette.isDark(context) ? 0.32 : 0.06,
                  ),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: child,
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: box,
      ),
    );
  }
}

class OrbitBadge extends StatelessWidget {
  const OrbitBadge({
    super.key,
    required this.label,
    this.tone = OrbitTone.neutral,
    this.withDot = false,
  });

  final String label;
  final OrbitTone tone;
  final bool withDot;

  @override
  Widget build(BuildContext context) {
    final dark = OrbitPalette.isDark(context);
    final (bg, fg, border) = switch (tone) {
      OrbitTone.indigo => (
          OrbitPalette.primary(context).withValues(alpha: dark ? 0.18 : 0.10),
          dark ? const Color(0xFFB4ACFF) : OrbitPalette.indigo,
          OrbitPalette.primary(context).withValues(alpha: 0.30),
        ),
      OrbitTone.blue => (
          OrbitPalette.blue.withValues(alpha: 0.12),
          dark ? const Color(0xFF8FB4FF) : const Color(0xFF2E63D6),
          OrbitPalette.blue.withValues(alpha: 0.28),
        ),
      OrbitTone.success => (
          OrbitPalette.success.withValues(alpha: 0.12),
          dark ? const Color(0xFF63D5AF) : OrbitPalette.success,
          OrbitPalette.success.withValues(alpha: 0.28),
        ),
      OrbitTone.warning => (
          OrbitPalette.warning.withValues(alpha: 0.14),
          dark ? const Color(0xFFF4B860) : OrbitPalette.warning,
          OrbitPalette.warning.withValues(alpha: 0.30),
        ),
      OrbitTone.error => (
          OrbitPalette.error.withValues(alpha: 0.12),
          dark ? const Color(0xFFFF8C9D) : OrbitPalette.error,
          OrbitPalette.error.withValues(alpha: 0.30),
        ),
      OrbitTone.citrus => (
          OrbitPalette.citrus.withValues(alpha: dark ? 0.22 : 0.36),
          dark ? OrbitPalette.citrus : OrbitPalette.ink,
          const Color(0xFFB2D844).withValues(alpha: 0.45),
        ),
      OrbitTone.coral => (
          OrbitPalette.coral.withValues(alpha: 0.16),
          dark ? const Color(0xFFFFA593) : const Color(0xFFB8422C),
          OrbitPalette.coral.withValues(alpha: 0.35),
        ),
      OrbitTone.neutral => (
          OrbitPalette.surface2(context),
          OrbitPalette.textSecondary(context),
          OrbitPalette.border(context),
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (withDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class OrbitStatTile extends StatelessWidget {
  const OrbitStatTile({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon,
    this.tone = OrbitTone.indigo,
    this.onTap,
  });

  final String label;
  final String value;
  final String? hint;
  final IconData? icon;
  final OrbitTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = switch (tone) {
      OrbitTone.success => OrbitPalette.success,
      OrbitTone.warning => OrbitPalette.warning,
      OrbitTone.error => OrbitPalette.error,
      OrbitTone.blue => OrbitPalette.blue,
      OrbitTone.coral => OrbitPalette.coral,
      _ => OrbitPalette.primary(context),
    };

    return OrbitCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OrbitPalette.secondary(context, size: 12.5),
                ),
              ),
              if (icon != null)
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 16, color: accent),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: OrbitPalette.figure(context, size: 22),
          ),
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(
              hint!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OrbitPalette.meta(context, size: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

class OrbitSectionHeader extends StatelessWidget {
  const OrbitSectionHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.description,
    this.trailing,
  });

  final String title;
  final String? eyebrow;
  final String? description;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                Text(
                  eyebrow!.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: OrbitPalette.primary(context),
                  ),
                ),
                const SizedBox(height: 3),
              ],
              Text(title, style: OrbitPalette.sectionTitle(context, size: 20)),
              if (description != null) ...[
                const SizedBox(height: 3),
                Text(description!, style: OrbitPalette.secondary(context)),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 12),
          trailing!,
        ],
      ],
    );
  }
}

class OrbitEmptyState extends StatelessWidget {
  const OrbitEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return OrbitCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: OrbitPalette.primarySoft(context),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              size: 24,
              color: OrbitPalette.primary(context),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: OrbitPalette.cardTitle(context),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: OrbitPalette.secondary(context),
          ),
          if (action != null) ...[
            const SizedBox(height: 14),
            action!,
          ],
        ],
      ),
    );
  }
}
