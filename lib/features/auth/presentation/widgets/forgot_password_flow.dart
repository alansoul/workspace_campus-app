// ============================================================================
// forgot_password_flow.dart
// Purpose: Two-step inline password recovery flow (request reset OTP, then
//          verify code and set a new password).
// Role in app: Displayed inside the auth screen when the user taps "Forgot
//              password"; coordinates OTP and reset calls with
//              `authFlowControllerProvider` and returns via `onCancel`.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/auth_models.dart';
import '../controllers/auth_controller.dart';
import 'auth_form_fields.dart';
import 'otp_code_boxes.dart';
import 'password_strength_checklist.dart';

/// Two-step password recovery flow: send reset OTP -> verify code & set password.
class ForgotPasswordFlow extends ConsumerStatefulWidget {
  /// Email address pre-filled from the parent sign-in form, if any.
  final String initialEmail;

  /// Callback invoked when the user exits recovery to return to Sign In.
  final VoidCallback onCancel;

  /// Creates a `ForgotPasswordFlow` widget.
  const ForgotPasswordFlow({
    super.key,
    required this.initialEmail,
    required this.onCancel,
  });

  /// Creates the mutable state managing the two-step reset flow.
  @override
  ConsumerState<ForgotPasswordFlow> createState() => _ForgotPasswordFlowState();
}

/// State for `ForgotPasswordFlow` handling validation, OTP step transition,
/// password visibility toggles, and submission to `authFlowControllerProvider`.
class _ForgotPasswordFlowState extends ConsumerState<ForgotPasswordFlow> {
  /// Controller for the account email input, seeded from `initialEmail`.
  late final TextEditingController _emailController;

  /// Controller for the new password input in step 2.
  final _newPasswordController = TextEditingController();

  /// Controller for confirming the new password in step 2.
  final _confirmPasswordController = TextEditingController();

  /// Tracks whether the reset OTP was sent (`false` = step 1, `true` = step 2).
  bool _codeSent = false;

  /// Current 6-digit OTP string entered by the user in step 2.
  String _otpCode = '';

  /// Whether the new password field hides characters.
  bool _obscureNew = true;

  /// Whether the confirm password field hides characters.
  bool _obscureConfirm = true;

  /// Seeds the email field with `widget.initialEmail` when mounted.
  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  /// Disposes all text editing controllers to prevent memory leaks.
  @override
  void dispose() {
    _emailController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  /// Validates the email address and requests a `OtpPurpose.resetPassword` code.
  Future<void> _sendResetCode() async {
    // Normalize email casing and whitespace before validation and API call.
    final email = _emailController.text.trim().toLowerCase();
    final notifier = ref.read(authFlowControllerProvider.notifier);

    // Basic client-side email check before contacting the backend.
    if (email.isEmpty || !email.contains('@')) {
      notifier.setValidationError('Please enter your registered email address.');
      return;
    }

    // Keep `advanceToVerifyStep: false` so this widget stays mounted and handles
    // its own transition to step 2 instead of navigating the parent auth screen.
    final ok = await notifier.requestOtp(
      email: email,
      purpose: OtpPurpose.resetPassword,
      advanceToVerifyStep: false,
    );
    // Advance to the OTP + new-password step only if the request succeeded.
    if (ok && mounted) {
      setState(() {
        _codeSent = true;
        _otpCode = '';
      });
    }
  }

  /// Validates the OTP and new passwords, then submits the password reset request.
  Future<void> _submitReset() async {
    final notifier = ref.read(authFlowControllerProvider.notifier);
    final email = _emailController.text.trim().toLowerCase();
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    // Guard against incomplete OTP, short password, or mismatched confirmation.
    if (_otpCode.length < 6) {
      notifier.setValidationError('Enter the 6-digit verification code.');
      return;
    }
    if (newPassword.length < 8) {
      notifier.setValidationError('Password must be at least 8 characters.');
      return;
    }
    if (newPassword != confirmPassword) {
      notifier.setValidationError('Passwords do not match.');
      return;
    }

    await notifier.resetPassword(
      email: email,
      otp: _otpCode,
      newPassword: newPassword,
    );
  }

  /// Builds either the email-entry step or the OTP-and-new-password step.
  @override
  Widget build(BuildContext context) {
    // Watch auth controller loading state to disable controls while requests run.
    final flowState = ref.watch(authFlowControllerProvider);
    final isLoading = flowState.isLoading;

    // Step 1: Collect registered email and request a 6-digit reset code.
    if (!_codeSent) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Informational callout explaining the recovery flow.
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: const Row(
              children: [
                Icon(Icons.lock_reset_rounded,
                    size: 18, color: AppColors.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Enter the email linked to your account and we will send a 6-digit code to reset your password.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FluidTextField(
            controller: _emailController,
            label: 'Account email',
            hint: 'student@univ.edu.in or you@gmail.com',
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            enabled: !isLoading,
            onSubmitted: (_) => _sendResetCode(),
          ),
          const SizedBox(height: 18),
          FluidPrimaryButton(
            label: 'Send Verification Code',
            trailingIcon: Icons.arrow_forward_rounded,
            isLoading: isLoading,
            onPressed: _sendResetCode,
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: isLoading ? null : widget.onCancel,
            icon: const Icon(Icons.arrow_back_rounded, size: 16),
            label: const Text('Back to Sign In'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
            ),
          ),
        ],
      );
    }

    // Step 2: Enter the 6-digit code and choose/confirm a new password.
    final email = _emailController.text.trim().toLowerCase();
    final newPass = _newPasswordController.text;
    final confirmPass = _confirmPasswordController.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Enter the 6-digit code sent to $email and create a strong new password.',
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        // Six-box OTP input; clears old error banners as soon as user edits.
        OtpCodeBoxes(
          value: _otpCode,
          enabled: !isLoading,
          onChanged: (code) {
            ref.read(authFlowControllerProvider.notifier).clearBanners();
            setState(() => _otpCode = code);
          },
        ),
        const SizedBox(height: 8),
        // Cooldown bar allowing the user to request another reset code.
        OtpResendBar(
          isLoading: isLoading,
          onResend: _sendResetCode,
        ),
        const SizedBox(height: 12),
        // New password input; `setState` updates the live checklist and CTA below.
        FluidTextField(
          controller: _newPasswordController,
          label: 'New password',
          hint: 'At least 8 characters',
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: _obscureNew,
          enabled: !isLoading,
          onChanged: (_) {
            ref.read(authFlowControllerProvider.notifier).clearBanners();
            setState(() {});
          },
          suffixIcon: IconButton(
            icon: Icon(
              _obscureNew
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
              color: AppColors.textSecondary,
            ),
            onPressed: () => setState(() => _obscureNew = !_obscureNew),
          ),
        ),
        const SizedBox(height: 12),
        // Confirm password input; triggers `_submitReset` on keyboard Done.
        FluidTextField(
          controller: _confirmPasswordController,
          label: 'Confirm new password',
          hint: 'Re-enter new password',
          prefixIcon: Icons.verified_outlined,
          obscureText: _obscureConfirm,
          textInputAction: TextInputAction.done,
          enabled: !isLoading,
          onChanged: (_) {
            ref.read(authFlowControllerProvider.notifier).clearBanners();
            setState(() {});
          },
          onSubmitted: (_) => _submitReset(),
          suffixIcon: IconButton(
            icon: Icon(
              _obscureConfirm
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
              color: AppColors.textSecondary,
            ),
            onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
          ),
        ),
        const SizedBox(height: 12),
        // Live visual feedback on password length, character mix, and match.
        PasswordStrengthChecklist(
          password: newPass,
          confirmPassword: confirmPass,
        ),
        const SizedBox(height: 18),
        // Submit button stays disabled until OTP length and password rules pass.
        FluidPrimaryButton(
          label: 'Reset Password & Sign In',
          isLoading: isLoading,
          onPressed: (_otpCode.length == 6 &&
                  newPass.length >= 8 &&
                  newPass == confirmPass)
              ? _submitReset
              : null,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: isLoading ? null : widget.onCancel,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textSecondary,
          ),
          child: const Text('Back to Sign In'),
        ),
      ],
    );
  }
}
