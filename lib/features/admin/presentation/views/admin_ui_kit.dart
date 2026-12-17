// ============================================================================
// admin_ui_kit.dart
// Purpose: Shared UI color tokens, reusable card/badge/stat widgets, and helper dialogs/formatters for admin screens.
// Role in app: Provides consistent light/dark admin styling and audit-reason prompts consumed by admin tab views.
// ============================================================================

import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

/// Color tokens and theme-aware palette helpers shared across admin views.
class AdminUiTokens {
  /// High-contrast lime accent used for featured stat cards and avatars.
  static const Color limeAccent = Color(0xFFD4FF52);

  /// Primary dark ink color used on light surfaces and lime highlights.
  static const Color inkPrimary = Color(0xFF101010);

  /// Soft neutral page background used in light mode.
  static const Color lightCanvas = Color(0xFFF5F5F5);

  /// Returns the main page background color for the current theme brightness.
  static Color canvas(BuildContext context) =>
      AppColors.isDark(context) ? AppColors.darkBackground : lightCanvas;

  /// Returns the elevated card surface color for the current theme.
  static Color surface(BuildContext context) =>
      AppColors.isDark(context) ? AppColors.card(context) : Colors.white;

  /// Returns the subtle outline border color for cards and dividers.
  static Color border(BuildContext context) =>
      AppColors.isDark(context)
          ? AppColors.darkBorder
          : const Color(0xFFE5E7EB);

  /// Returns the primary readable text color for the active theme.
  static Color ink(BuildContext context) =>
      AppColors.isDark(context) ? AppColors.textMain(context) : inkPrimary;

  /// Returns the secondary/muted text color for subtitles and hints.
  static Color muted(BuildContext context) =>
      AppColors.isDark(context)
          ? AppColors.textMuted(context)
          : const Color(0xFF6B7280);
}

/// Rounded, bordered container card styled with `AdminUiTokens`.
class AdminCard extends StatelessWidget {
  /// Creates an `AdminCard` wrapping `child` with optional spacing and `accentColor`.
  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.accentColor,
  });

  /// Content displayed inside the card.
  final Widget child;

  /// Inner padding around `child`.
  final EdgeInsetsGeometry padding;

  /// Optional outer margin around the card container.
  final EdgeInsetsGeometry? margin;

  /// Optional background override replacing the default theme surface color.
  final Color? accentColor;

  /// Builds the bordered, rounded container for the admin card.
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

/// Compact pill-shaped label used to highlight statuses, roles, and tags.
class AdminBadge extends StatelessWidget {
  /// Creates an `AdminBadge` with `label` and optional `background`/`foreground` colors.
  const AdminBadge({
    super.key,
    required this.label,
    this.background,
    this.foreground,
  });

  /// Text shown inside the pill badge.
  final String label;

  /// Optional pill fill color; defaults to a subtle neutral tint for the theme.
  final Color? background;

  /// Optional label text color; defaults to `AdminUiTokens.ink`.
  final Color? foreground;

  /// Builds the pill-shaped badge with theme-aware fallback colors.
  @override
  Widget build(BuildContext context) {
    // Fall back to a subtle neutral fill and primary ink when custom colors are omitted.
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

/// Tappable KPI metric card displaying a label, icon, primary value, and optional hint.
class AdminStatCard extends StatelessWidget {
  /// Creates an `AdminStatCard` for displaying a single dashboard metric.
  const AdminStatCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon = Icons.analytics_outlined,
    this.highlight = false,
    this.onTap,
  });

  /// Short metric title rendered at the top of the card.
  final String label;

  /// Formatted metric value rendered in large bold typography.
  final String value;

  /// Optional supporting caption rendered below `value`.
  final String? hint;

  /// Decorative icon displayed in the top-right corner.
  final IconData icon;

  /// When `true`, styles the card with the lime accent background and dark ink.
  final bool highlight;

  /// Optional tap callback for drilling down into the metric.
  final VoidCallback? onTap;

  /// Builds the interactive metric card with highlight or standard surface styling.
  @override
  Widget build(BuildContext context) {
    // Highlighted cards always use dark ink on the bright lime surface regardless of theme.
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
              // Top row: metric label paired with a subtle icon.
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
              // Primary metric number/value.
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
              // Optional secondary footnote when provided.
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

/// Opens a modal dialog prompting an admin to enter a reason or value (minimum 3 characters).
///
/// Returns the trimmed string when confirmed, or `null` if the dialog is cancelled.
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
            // Require at least 3 non-whitespace characters so audit logs stay meaningful.
            final text = ctrl.text.trim();
            if (text.length < 3) return;
            Navigator.of(ctx).pop(text);
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  // Dispose the controller once the dialog closes to avoid leaking text editing resources.
  ctrl.dispose();
  return result;
}

/// Formats an integer/numeric `minor` currency value (paise) into a rupee string (`₹`).
///
/// Omits decimal places for whole rupees and falls back to `₹0` for non-numeric input.
String formatMinorRupees(dynamic minor) {
  final val = (minor is num) ? minor.toInt() : 0;
  // Divide minor units (paise) by 100 and omit ".00" when there are no leftover paise.
  return '₹${(val / 100).toStringAsFixed(val % 100 == 0 ? 0 : 2)}';
}

/// Maps an administrative `status` string to a semantic badge foreground color.
Color statusBadgeColor(String status) {
  switch (status.toUpperCase()) {
    // Healthy / approved / active states -> green.
    case 'ACTIVE':
    case 'SETTLED':
    case 'CAPTURED':
    case 'VERIFIED':
    case 'RESOLVED':
    case 'UP':
    case 'HEALTHY':
    case 'OK':
      return const Color(0xFF16A34A);
    // Pending / in-review / degraded states -> amber.
    case 'PENDING':
    case 'UNDER_REVIEW':
    case 'IN_PROGRESS':
    case 'OPEN':
    case 'DEGRADED':
      return const Color(0xFFD97706);
    // Restricted / failed / critical states -> red.
    case 'SUSPENDED':
    case 'BANNED':
    case 'FAILED':
    case 'DISPUTED':
    case 'DOWN':
      return const Color(0xFFDC2626);
    // Unknown or neutral fallback states -> slate gray.
    default:
      return const Color(0xFF4B5563);
  }
}
