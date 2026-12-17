// ============================================================================
// northstar_modal_sheet.dart
// Purpose: Reusable rounded modal card (`NorthstarModalCard`) and matching
//          styled input decoration helper (`northstarFieldDecoration`) used by
//          freelance dialogs across the Northstar workspace.
// Role in app: Shared presentation widget in `features/freelance` replacing
//              default Material `AlertDialog` widgets with a unified light/dark
//              card layout.
// ============================================================================

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

/// Builds a consistent rounded, theme-aware `InputDecoration` for text fields
/// inside `NorthstarModalCard` dialogs.
InputDecoration northstarFieldDecoration(
  BuildContext context, {
  required String labelText,
  String? hintText,
  Widget? prefixIcon,
}) {
  // Read the active card border color so enabled and resting borders stay consistent.
  final borderColor = AppColors.cardBorder(context);
  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    prefixIcon: prefixIcon,
    filled: true,
    fillColor: Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF0B1220)
        : const Color(0xFFF8FAFC),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: borderColor),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: borderColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFF0F9D68), width: 1.5),
    ),
  );
}

/// Clean rounded white/dark modal card replacing dated Material `AlertDialog`s
/// with a structured header, scrollable body, and right-aligned action bar.
class NorthstarModalCard extends StatelessWidget {
  /// Creates a `NorthstarModalCard` with a required `title`, `body`, and `actions`.
  const NorthstarModalCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.body,
    required this.actions,
    this.maxWidth = 500,
    this.icon,
  });

  /// Primary heading displayed at the top of the modal card.
  final String title;

  /// Optional helper text shown directly beneath `title`.
  final String? subtitle;

  /// Main interactive content rendered inside a scrollable region.
  final Widget body;

  /// Footer action buttons (typically Cancel and Submit) aligned to the end.
  final List<Widget> actions;

  /// Maximum dialog width in logical pixels (defaults to `500`).
  final double maxWidth;

  /// Optional leading icon rendered inside a tinted badge in the header.
  final IconData? icon;

  /// Builds the responsive, scrollable modal dialog card with header, body, and footer.
  @override
  Widget build(BuildContext context) {
    // Resolve light/dark surface and typography colors from the active theme.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF101827) : Colors.white;
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      // Constrain width for tablet/desktop and cap height to 88% of the screen
      // so long forms scroll cleanly instead of overflowing.
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                blurRadius: 34,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Modal header: optional icon badge, title/subtitle, and close button.
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 14, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (icon != null) ...[
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F9D68)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          icon,
                          size: 20,
                          color: const Color(0xFF0F9D68),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: textMain,
                              letterSpacing: -0.2,
                            ),
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitle!,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: textMuted,
                        size: 20,
                      ),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: border),
              // Scrollable body area so tall forms remain usable on smaller screens.
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                  child: body,
                ),
              ),
              Divider(height: 1, color: border),
              // Modal footer: right-aligned action buttons.
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: actions,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
