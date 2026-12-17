// ============================================================================
// capsule_card.dart
// Purpose: Reusable pill-shaped gradient launcher card for workspace modules.
// Role in app: Rendered inside `MobilePastelHome` for Academics, Channels &
//              Spaces, and Freelance Hub entries.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';

/// Gradient module launcher card featuring a category pill, title, subtitle,
/// and a trailing SVG illustration or circular icon badge.
class CapsuleCard extends StatelessWidget {
  /// Short label displayed inside the top uppercase capsule badge.
  final String badgeText;

  /// Primary module heading displayed on the card.
  final String title;

  /// Secondary description summarizing the module's features.
  final String subtitle;

  /// Fallback Material icon used when `svgAssetPath` is null.
  final IconData icon;

  /// Foreground color applied to the fallback `icon`.
  final Color iconColor;

  /// Circular badge fill behind `icon` when no SVG asset is supplied.
  final Color iconBackgroundColor;

  /// Diagonal linear gradient colors for the card surface and drop shadow.
  final List<Color> gradientColors;

  /// Optional SVG asset path rendered on the right side instead of `icon`.
  final String? svgAssetPath;

  /// Callback invoked when the user taps the card.
  final VoidCallback onTap;

  /// Creates a `CapsuleCard` with gradient styling and tap feedback.
  const CapsuleCard({
    super.key,
    required this.badgeText,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.iconBackgroundColor,
    required this.gradientColors,
    this.svgAssetPath,
    required this.onTap,
  });

  /// Builds the rounded gradient card with ink ripple feedback and trailing artwork.
  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    // Outer container handles rounded corners, diagonal gradient, and soft shadow.
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: gradientColors.last.withValues(alpha: isDark ? 0.25 : 0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      // Transparent Material + InkWell keeps ripple highlights clipped to the 28px radius.
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Text Column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // iOS-Style Top Capsule Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.black.withValues(alpha: 0.35)
                              : Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          badgeText.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: isDark
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFF334155),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Title
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFF8FAFC)
                              : const Color(0xFF0F172A),
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Subtitle Info
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: (isDark
                                  ? const Color(0xFFCBD5E1)
                                  : const Color(0xFF334155))
                              .withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                // Right Character / Icon Illustration Badge
                // Prefer custom SVG artwork when provided; otherwise show a circular icon badge.
                svgAssetPath != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SvgPicture.asset(
                          svgAssetPath!,
                          width: 58,
                          height: 58,
                          fit: BoxFit.contain,
                        ),
                      )
                    : Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: iconBackgroundColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(icon, color: iconColor, size: 30),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}