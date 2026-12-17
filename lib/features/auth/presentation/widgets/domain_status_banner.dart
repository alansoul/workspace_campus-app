// ============================================================================
// domain_status_banner.dart
// Purpose: Live feedback pill showing whether an entered email belongs to a
//          registered university, an admin account, Gmail, or an invalid domain.
// Role in app: Displayed inside `LoginScreen` Page 1 and Page 2 directly
//              below the email field/chip based on `DomainResolution` state.
// ============================================================================

import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/auth_models.dart';

/// Displays verified campus/Gmail identity and safe account status (admin/existing/new).
class DomainStatusBanner extends StatelessWidget {
  final DomainResolution? resolution;
  final bool isResolving;

  /// Creates a `DomainStatusBanner` reflecting current `resolution` and loading state.
  const DomainStatusBanner({
    super.key,
    required this.resolution,
    required this.isResolving,
  });

  /// Renders the resolving spinner, verified university/Gmail badge, or warning box.
  @override
  Widget build(BuildContext context) {
    // State 1: Domain lookup HTTP call is currently in flight.
    if (isResolving) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.primaryContainer,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
            SizedBox(width: 9),
            Text(
              'Checking domain & account status...',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      );
    }

    // State 2: Nothing resolved yet (email incomplete or cleared).
    final res = resolution;
    if (res == null) return const SizedBox.shrink();

    // State 3: Allowed registered university domain (with Admin vs Campus Verified pill).
    if (res.allowed && res.isUniversity && res.universityName != null) {
      return _BadgeBox(
        background: const Color(0xFFE8F0FE),
        borderColor: const Color(0xFFD2E3FC),
        icon: res.isUniversityAdmin
            ? Icons.admin_panel_settings_rounded
            : Icons.verified_user_rounded,
        iconColor: AppColors.primary,
        title: res.universityName!,
        subtitle: _buildAccountStatusText(res),
        badgeText: res.isUniversityAdmin ? 'Admin Account' : 'Campus Verified',
        badgeColor:
            res.isUniversityAdmin ? AppColors.accentIndigo : AppColors.primary,
      );
    }

    // State 4: Allowed personal `@gmail.com` account.
    if (res.allowed && res.isGmail) {
      return _BadgeBox(
        background: const Color(0xFFF8FAFC),
        borderColor: AppColors.border,
        icon: Icons.alternate_email_rounded,
        iconColor: AppColors.textSecondary,
        title: 'Personal Google Account',
        subtitle: _buildAccountStatusText(res),
        badgeText: 'Individual',
        badgeColor: const Color(0xFF475569),
      );
    }

    // State 5: Disallowed domain or transient server connectivity error.
    if (!res.allowed && (res.errorMessage?.isNotEmpty ?? false)) {
      return Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 17,
              color: AppColors.warning,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    res.isNetworkError
                        ? 'Could not reach server'
                        : 'Domain not registered yet',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF92400E),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    res.errorMessage!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  /// Summarizes safe account existence/password status (`null` when not returned by backend).
  static String? _buildAccountStatusText(DomainResolution res) {
    if (res.accountExists == null) return null;
    if (res.isUniversity && res.isUniversityAdmin) {
      return 'University Administrator verified • Ready to sign in';
    }
    if (res.accountExists == true) {
      return res.hasPassword == true
          ? 'Existing account found • Sign in with Password or OTP'
          : 'Account found • Verify via OTP to finish password setup';
    }
    return 'New email • Register to verify and activate account';
  }
}

/// Reusable compact status card showing an icon, title, optional subtitle, and pill badge.
class _BadgeBox extends StatelessWidget {
  final Color background;
  final Color borderColor;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final String badgeText;
  final Color badgeColor;

  /// Creates a `_BadgeBox` for displaying resolved campus or personal account status.
  const _BadgeBox({
    required this.background,
    required this.borderColor,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.badgeText,
    required this.badgeColor,
    this.subtitle,
  });

  /// Builds the bordered horizontal status row with trailing role/verification badge.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badgeText,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
