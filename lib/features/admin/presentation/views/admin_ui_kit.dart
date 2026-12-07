import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class AdminUiTokens {
  static const Color limeAccent = Color(0xFFD4FF52);
  static const Color inkPrimary = Color(0xFF101010);
  static const Color lightCanvas = Color(0xFFF5F5F5);

  static Color canvas(BuildContext context) =>
      AppColors.isDark(context) ? AppColors.darkBackground : lightCanvas;

  static Color surface(BuildContext context) =>
      AppColors.isDark(context) ? AppColors.card(context) : Colors.white;

  static Color border(BuildContext context) =>
      AppColors.isDark(context)
          ? AppColors.darkBorder
          : const Color(0xFFE5E7EB);

  static Color ink(BuildContext context) =>
      AppColors.isDark(context) ? AppColors.textMain(context) : inkPrimary;

  static Color muted(BuildContext context) =>
      AppColors.isDark(context)
          ? AppColors.textMuted(context)
          : const Color(0xFF6B7280);
}

class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.accentColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: accentColor ?? AdminUiTokens.surface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AdminUiTokens.border(context)),
      ),
      child: child,
    );
  }
}

class AdminBadge extends StatelessWidget {
  const AdminBadge({
    super.key,
    required this.label,
    this.background,
    this.foreground,
  });

  final String label;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final bg = background ??
        (AppColors.isDark(context)
            ? const Color(0xFF232533)
            : const Color(0xFFF3F4F6));
    final fg = foreground ?? AdminUiTokens.ink(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

class AdminStatCard extends StatelessWidget {
  const AdminStatCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon = Icons.analytics_outlined,
    this.highlight = false,
    this.onTap,
  });

  final String label;
  final String value;
  final String? hint;
  final IconData icon;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = highlight
        ? AdminUiTokens.limeAccent
        : AdminUiTokens.surface(context);
    final fg = highlight ? AdminUiTokens.inkPrimary : AdminUiTokens.ink(context);
    final sub = highlight
        ? const Color(0xFF374151)
        : AdminUiTokens.muted(context);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: highlight
                  ? AdminUiTokens.inkPrimary.withValues(alpha: 0.12)
                  : AdminUiTokens.border(context),
            ),
          ),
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
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: sub,
                      ),
                    ),
                  ),
                  Icon(icon, size: 16, color: fg.withValues(alpha: 0.72)),
                ],
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                  color: fg,
                ),
              ),
              if (hint != null)
                Text(
                  hint!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: sub),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> showAdminReasonPrompt(
  BuildContext context, {
  required String title,
  required String hint,
  String confirmLabel = 'Confirm',
  String initialValue = '',
}) async {
  final ctrl = TextEditingController(text: initialValue);
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final text = ctrl.text.trim();
            if (text.length < 3) return;
            Navigator.of(ctx).pop(text);
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}

String formatMinorRupees(dynamic minor) {
  final val = (minor is num) ? minor.toInt() : 0;
  return '₹${(val / 100).toStringAsFixed(val % 100 == 0 ? 0 : 2)}';
}

Color statusBadgeColor(String status) {
  switch (status.toUpperCase()) {
    case 'ACTIVE':
    case 'SETTLED':
    case 'CAPTURED':
    case 'VERIFIED':
    case 'RESOLVED':
    case 'UP':
    case 'HEALTHY':
    case 'OK':
      return const Color(0xFF16A34A);
    case 'PENDING':
    case 'UNDER_REVIEW':
    case 'IN_PROGRESS':
    case 'OPEN':
    case 'DEGRADED':
      return const Color(0xFFD97706);
    case 'SUSPENDED':
    case 'BANNED':
    case 'FAILED':
    case 'DISPUTED':
    case 'DOWN':
      return const Color(0xFFDC2626);
    default:
      return const Color(0xFF4B5563);
  }
}
