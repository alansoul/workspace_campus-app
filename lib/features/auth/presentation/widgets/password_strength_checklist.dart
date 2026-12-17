// ============================================================================
// password_strength_checklist.dart
// Purpose: Live checklist showing password rule satisfaction and optional
//          confirm-password match status.
// Role in app: Embedded beneath password fields in sign-up, `ForgotPasswordFlow`,
//              and `UniversityOnboardingSheet` for real-time user guidance.
// ============================================================================

import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/auth_models.dart';

/// Live animated checklist showing password rules + optional confirmation match.
class PasswordStrengthChecklist extends StatelessWidget {
  /// Current password text being evaluated.
  final String password;

  /// Optional confirmation password; when non-null, a "Passwords match" row appears.
  final String? confirmPassword;

  /// Creates a `PasswordStrengthChecklist`.
  const PasswordStrengthChecklist({
    super.key,
    required this.password,
    this.confirmPassword,
  });

  /// Builds the bordered checklist container with individual rule rows.
  @override
  Widget build(BuildContext context) {
    // Evaluate length, uppercase, and number/symbol rules via shared model helper.
    final req = PasswordRequirements.evaluate(password);
    // Only show and evaluate the match row when a confirm field is supplied.
    final showMatch = confirmPassword != null;
    final matches =
        showMatch && password.isNotEmpty && password == confirmPassword;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.inputFill.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _RuleRow(
            satisfied: req.hasMinLength,
            label: 'At least 8 characters',
          ),
          const SizedBox(height: 6),
          _RuleRow(
            satisfied: req.hasUppercase,
            label: 'One uppercase letter (recommended)',
          ),
          const SizedBox(height: 6),
          _RuleRow(
            satisfied: req.hasNumberOrSymbol,
            label: 'One number or symbol (recommended)',
          ),
          // Render confirmation match rule only on screens that have two fields.
          if (showMatch) ...[
            const SizedBox(height: 6),
            _RuleRow(
              satisfied: matches,
              label: 'Passwords match',
            ),
          ],
        ],
      ),
    );
  }
}

/// Single row in `PasswordStrengthChecklist` showing an animated status badge
/// alongside the rule description.
class _RuleRow extends StatelessWidget {
  /// Whether this rule is currently met.
  final bool satisfied;

  /// Human-readable description of the password rule.
  final String label;

  /// Creates a `_RuleRow`.
  const _RuleRow({required this.satisfied, required this.label});

  /// Builds the circular indicator badge and rule label text.
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Smoothly transition between green check badge and neutral dot.
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: satisfied
                ? AppColors.success
                : Colors.white.withValues(alpha: 0.8),
            shape: BoxShape.circle,
            border: Border.all(
              color: satisfied ? AppColors.success : AppColors.border,
            ),
          ),
          child: Icon(
            satisfied ? Icons.check_rounded : Icons.circle,
            size: satisfied ? 12 : 5,
            color: satisfied ? Colors.white : AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: satisfied ? FontWeight.w600 : FontWeight.w400,
              color:
                  satisfied ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
