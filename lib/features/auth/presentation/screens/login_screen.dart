// ============================================================================
// login_screen.dart
// Purpose: Multi-step authentication screen supporting email domain discovery,
//          password or OTP sign-in, registration with password setup, password
//          reset, Google OAuth, and university organisation onboarding.
// Role in app: Root unauthenticated view shown when `authControllerProvider`
//              has no active user. Renders a centered card on mobile (`< 900`)
//              and a split showcase + auth card layout on desktop (`>= 900`).
// ============================================================================

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/northstar_logo.dart';
import '../../data/models/auth_models.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_form_fields.dart';
import '../widgets/domain_status_banner.dart';
import '../widgets/fluid_auth_backdrop.dart';
import '../widgets/forgot_password_flow.dart';
import '../widgets/google_oauth_button.dart';
import '../widgets/otp_code_boxes.dart';
import '../widgets/password_strength_checklist.dart';
import '../widgets/segmented_pill_switch.dart';
import '../widgets/university_onboarding_sheet.dart';

/// Multi-step authentication screen driven by `authFlowControllerProvider`.
class LoginScreen extends ConsumerStatefulWidget {
  /// Creates the root `LoginScreen`.
  const LoginScreen({super.key});

  /// Creates the mutable state object that manages form controllers and timers.
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

/// Manages text input controllers, domain lookup debouncing, and OAuth resume
/// timeouts across the steps of `LoginScreen`.
class _LoginScreenState extends ConsumerState<LoginScreen>
    with WidgetsBindingObserver {
  // Form input controllers shared across steps (so email/name carry forward cleanly).
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Timers for debounced domain lookups and cancelling abandoned Google OAuth tabs.
  Timer? _domainDebounce;
  Timer? _googleResumeTimer;

  // Password visibility toggles and current 6-digit OTP entry buffer.
  bool _obscurePassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  String _otpCode = '';

  /// Registers the app lifecycle observer so we detect when the user returns from
  /// an external Google OAuth browser tab.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Cleans up lifecycle observer, active timers, and all text controllers.
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _domainDebounce?.cancel();
    _googleResumeTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  /// Cancels a pending Google sign-in if the user returns to the app without
  /// receiving an OAuth callback within a short grace period.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final flow = ref.read(authFlowControllerProvider);
      if (flow.isGoogleLoading) {
        _googleResumeTimer?.cancel();
        // Allow brief window for an in-flight localhost callback before cancelling
        _googleResumeTimer = Timer(const Duration(milliseconds: 1800), () {
          if (!mounted) return;
          if (ref.read(authFlowControllerProvider).isGoogleLoading) {
            ref.read(authFlowControllerProvider.notifier).cancelGoogleSignIn();
          }
        });
      }
    }
  }

  /// Debounces email typing for 300ms before querying `/auth/resolve-domain`.
  void _onEmailChanged(String value) {
    _domainDebounce?.cancel();
    final notifier = ref.read(authFlowControllerProvider.notifier);
    notifier.clearBanners();

    final trimmed = value.trim();
    // Skip API calls until the typed text has an `@` and a domain dot.
    if (!trimmed.contains('@') || !trimmed.split('@').last.contains('.')) {
      notifier.clearDomainResolution();
      return;
    }
    _domainDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        ref.read(authFlowControllerProvider.notifier).resolveDomain(trimmed);
      }
    });
  }

  /// Validates the entered email (and name if signing up) and advances from Page 1.
  Future<void> _submitEmailEntry() async {
    _domainDebounce?.cancel();
    await ref.read(authFlowControllerProvider.notifier).continueFromEmail(
          email: _emailController.text.trim().toLowerCase(),
          fullName: _nameController.text.trim(),
        );
    if (mounted) {
      setState(() => _otpCode = '');
    }
  }

  /// Submits either an OTP send request or email/password login from Page 2.
  Future<void> _submitAuthMethod() async {
    final flow = ref.read(authFlowControllerProvider);
    final notifier = ref.read(authFlowControllerProvider.notifier);
    final email = _emailController.text.trim().toLowerCase();

    if (flow.method == AuthMethod.otp) {
      await notifier.requestOtp(email: email, purpose: OtpPurpose.login);
      if (mounted) setState(() => _otpCode = '');
      return;
    }

    final password = _passwordController.text;
    if (password.isEmpty) {
      notifier.setValidationError('Please enter your password.');
      return;
    }
    await notifier.signInWithPassword(email: email, password: password);
  }

  /// Verifies the 6-digit OTP entered on Page 3.
  Future<void> _submitOtpVerification() async {
    final flow = ref.read(authFlowControllerProvider);
    final notifier = ref.read(authFlowControllerProvider.notifier);
    final email = _emailController.text.trim().toLowerCase();

    if (_otpCode.length < 6) {
      notifier.setValidationError('Enter the 6-digit verification code.');
      return;
    }

    await notifier.verifyOtp(
      email: email,
      otp: _otpCode,
      fullName:
          flow.mode == AuthMode.signUp ? _nameController.text.trim() : null,
    );
  }

  /// Validates password length and confirmation match before completing Page 4 setup.
  Future<void> _submitSetPassword() async {
    final notifier = ref.read(authFlowControllerProvider.notifier);
    final email = _emailController.text.trim().toLowerCase();
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (newPassword.length < 8) {
      notifier.setValidationError('Password must be at least 8 characters.');
      return;
    }
    if (newPassword != confirmPassword) {
      notifier.setValidationError('Passwords do not match.');
      return;
    }

    await notifier.completePasswordSetup(
      email: email,
      password: newPassword,
      fullName: _nameController.text.trim(),
    );
  }

  /// Builds the responsive aurora backdrop, frosted auth card, and desktop showcase.
  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(authFlowControllerProvider);
    final size = MediaQuery.sizeOf(context);
    // Responsive breakpoint: desktop uses a 2-column layout when width >= 900.
    final isDesktop = size.width >= 900;
    // Bound the frosted card height so short viewports stay scrollable without clipping.
    final cardHeight = math.min(
      548.0,
      math.max(360.0, size.height - (isDesktop ? 170.0 : 210.0)),
    );

    // University onboarding card + terms notice shown below the card (desktop) or screen bottom (mobile).
    final bottomFooter = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _UniversityOnboardingCard(
          onTap: () => UniversityOnboardingSheet.show(context),
        ),
        const SizedBox(height: 8),
        const Text(
          'By continuing, you agree to Northstar Terms & Privacy Policy.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );

    // Main frosted glass container holding the dynamic step header, banners, and active step form.
    final authCard = SizedBox(
      height: cardHeight,
      child: FrostedGlassCard(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(flow),
            const SizedBox(height: 12),
            Expanded(
              // Smoothly animate transitions when moving between auth steps.
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: SingleChildScrollView(
                  key: ValueKey('scroll_${flow.step.name}'),
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (flow.errorMessage != null) ...[
                        AuthFeedbackBanner(
                          message: flow.errorMessage!,
                          isError: true,
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (flow.infoMessage != null) ...[
                        AuthFeedbackBanner(
                          message: flow.infoMessage!,
                          isError: false,
                        ),
                        const SizedBox(height: 10),
                      ],
                      _buildPageContent(flow),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    // On desktop, pair the footer directly beneath the right-hand auth card.
    final authColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        authCard,
        if (isDesktop) ...[
          const SizedBox(height: 14),
          bottomFooter,
        ],
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.auroraLavender,
      body: FluidAuthBackdrop(
        maxWidth: isDesktop ? 1020 : 440,
        // On mobile (`width < 900`), pass footer to `FluidAuthBackdrop` so it pins neatly at the bottom.
        bottomFooter: isDesktop ? null : bottomFooter,
        child: isDesktop
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 40),
                      child: _DesktopShowcasePanel(
                        onCreateOrg: () =>
                            UniversityOnboardingSheet.show(context),
                      ),
                    ),
                  ),
                  SizedBox(width: 440, child: authColumn),
                ],
              )
            : authColumn,
      ),
    );
  }

  /// Renders either the Northstar logo (Page 1) or a Back button (sub-pages),
  /// paired with the step-specific headline and subtitle.
  Widget _buildHeader(AuthFlowState flow) {
    final showBack = flow.step != AuthStep.credentials;
    String title = 'Northstar Workspace';
    String subtitle;

    // Map each `AuthStep` to contextual header copy.
    switch (flow.step) {
      case AuthStep.credentials:
        subtitle = flow.mode == AuthMode.signIn
            ? 'Sign in with your university or Google account'
            : 'Create your campus workspace account';
        break;
      case AuthStep.authMethod:
        title = flow.domainResolution?.isUniversityAdmin == true
            ? 'Admin Sign In'
            : 'Verify Identity';
        subtitle = 'Choose how you want to authenticate';
        break;
      case AuthStep.verifyOtp:
        title = 'Enter Verification Code';
        subtitle =
            'Sent a 6-digit code to ${_emailController.text.trim()}';
        break;
      case AuthStep.setPassword:
        title = 'Create Password';
        subtitle = 'Email verified! Secure your account to continue.';
        break;
      case AuthStep.forgotPassword:
        title = 'Reset Password';
        subtitle = 'Verify your email with a 6-digit code';
        break;
    }

    return Column(
      children: [
        if (showBack)
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              onTap: flow.isLoading
                  ? null
                  : () {
                      // From Set Password, step back to OTP verification; otherwise return to Page 1.
                      final backStep = flow.step == AuthStep.setPassword
                          ? AuthStep.verifyOtp
                          : AuthStep.credentials;
                      ref
                          .read(authFlowControllerProvider.notifier)
                          .goToStep(backStep);
                    },
              borderRadius: BorderRadius.circular(999),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_back_rounded,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Back',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          const NorthstarLogo(size: 72, mode: NorthstarLogoMode.signature),
        SizedBox(height: showBack ? 6 : 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  /// Selects the active form page widget corresponding to `flow.step`.
  Widget _buildPageContent(AuthFlowState flow) {
    switch (flow.step) {
      case AuthStep.authMethod:
        return _buildAuthMethodPage(flow);
      case AuthStep.verifyOtp:
        return _buildVerifyOtpPage(flow);
      case AuthStep.setPassword:
        return _buildSetPasswordPage(flow);
      case AuthStep.forgotPassword:
        return ForgotPasswordFlow(
          initialEmail: _emailController.text.trim(),
          onCancel: () => ref
              .read(authFlowControllerProvider.notifier)
              .goToStep(AuthStep.authMethod),
        );
      case AuthStep.credentials:
        return _buildEntryPage(flow);
    }
  }

  /// PAGE 1: Clean minimal email entry + Login/Register toggle + Google OAuth.
  Widget _buildEntryPage(AuthFlowState flow) {
    final notifier = ref.read(authFlowControllerProvider.notifier);
    final isSignUp = flow.mode == AuthMode.signUp;
    final hasInvalidDomain =
        flow.domainResolution != null && !flow.domainResolution!.allowed;
    // Block Continue only for explicitly disallowed domains; allow retrying network failures.
    final hasBlockedDomain =
        hasInvalidDomain && !flow.domainResolution!.isNetworkError;
    final showBanner = _emailController.text.trim().contains('@') &&
        (flow.isResolvingDomain || flow.domainResolution != null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Login vs Register mode pill toggle.
        SegmentedPillSwitch<AuthMode>(
          value: flow.mode,
          leftValue: AuthMode.signIn,
          rightValue: AuthMode.signUp,
          leftLabel: 'Login',
          rightLabel: 'Register',
          onChanged: (mode) {
            notifier.switchMode(mode);
            _onEmailChanged(_emailController.text);
          },
        ),
        const SizedBox(height: 12),
        // Full Name is only required during new account registration.
        if (isSignUp) ...[
          FluidTextField(
            controller: _nameController,
            label: 'Full Name',
            hint: 'e.g. Rohan Singh',
            prefixIcon: Icons.person_outline_rounded,
            enabled: !flow.isLoading && !flow.isGoogleLoading,
            onChanged: (_) => notifier.clearBanners(),
          ),
          const SizedBox(height: 8),
        ],
        FluidTextField(
          controller: _emailController,
          label: 'Email address',
          hint: 'student@univ.edu.in or you@gmail.com',
          prefixIcon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          enabled: !flow.isLoading && !flow.isGoogleLoading,
          hasWarningBorder: hasInvalidDomain,
          onChanged: _onEmailChanged,
          onSubmitted: (_) => _submitEmailEntry(),
        ),
        // Live campus / Gmail verification badge once the user types an `@` address.
        if (showBanner) ...[
          const SizedBox(height: 8),
          DomainStatusBanner(
            resolution: flow.domainResolution,
            isResolving: flow.isResolvingDomain,
          ),
        ],
        const SizedBox(height: 12),
        FluidPrimaryButton(
          label: 'Continue',
          trailingIcon: Icons.arrow_forward_rounded,
          isLoading: flow.isLoading,
          useDarkPill: isSignUp,
          onPressed: (hasBlockedDomain || flow.isGoogleLoading)
              ? null
              : _submitEmailEntry,
        ),
        const SizedBox(height: 10),
        // Visual divider separating email flow from Google OAuth.
        const Row(
          children: [
            Expanded(child: Divider(color: AppColors.border)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'OR',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            Expanded(child: Divider(color: AppColors.border)),
          ],
        ),
        const SizedBox(height: 10),
        GoogleOAuthButton(
          isLoading: flow.isGoogleLoading,
          onPressed: flow.isLoading ? null : notifier.signInWithGoogle,
          onCancel: notifier.cancelGoogleSignIn,
        ),
      ],
    );
  }

  /// PAGE 2: Dedicated Password / OTP authentication step with verified identity badge.
  Widget _buildAuthMethodPage(AuthFlowState flow) {
    final notifier = ref.read(authFlowControllerProvider.notifier);
    final email = _emailController.text.trim().toLowerCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Read-only email summary chip with a quick "Change" action back to Page 1.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE0E7FF)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.alternate_email_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: flow.isLoading
                    ? null
                    : () => notifier.goToStep(AuthStep.credentials),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Change',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        if (flow.domainResolution != null) ...[
          const SizedBox(height: 10),
          DomainStatusBanner(
            resolution: flow.domainResolution,
            isResolving: false,
          ),
        ],
        const SizedBox(height: 12),
        // Switch between Password sign-in and passwordless 6-digit OTP sign-in.
        SegmentedPillSwitch<AuthMethod>(
          value: flow.method,
          leftValue: AuthMethod.password,
          rightValue: AuthMethod.otp,
          leftLabel: 'Password',
          rightLabel: 'OTP Code',
          leftIcon: Icons.lock_outline_rounded,
          rightIcon: Icons.mark_email_read_outlined,
          height: 42,
          activeColor: AppColors.accentIndigo,
          onChanged: notifier.switchMethod,
        ),
        const SizedBox(height: 12),
        if (flow.method == AuthMethod.password) ...[
          FluidTextField(
            controller: _passwordController,
            label: 'Password',
            hint: 'Enter your password',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            enabled: !flow.isLoading,
            onChanged: (_) => notifier.clearBanners(),
            onSubmitted: (_) => _submitAuthMethod(),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
                color: AppColors.textSecondary,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: flow.isLoading
                  ? null
                  : () => notifier.goToStep(AuthStep.forgotPassword),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              ),
              child: const Text(
                'Forgot password?',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ] else ...[
          // Informational box displayed when OTP method is active.
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Text(
              'We will send a 6-digit login verification code to $email.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textPrimary,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        FluidPrimaryButton(
          label: flow.method == AuthMethod.otp ? 'Send OTP Code' : 'Sign In',
          trailingIcon: flow.method == AuthMethod.otp
              ? Icons.arrow_forward_rounded
              : Icons.login_rounded,
          isLoading: flow.isLoading,
          onPressed: _submitAuthMethod,
        ),
      ],
    );
  }

  /// PAGE 3: Spacious 6-digit OTP verification screen.
  Widget _buildVerifyOtpPage(AuthFlowState flow) {
    final notifier = ref.read(authFlowControllerProvider.notifier);
    final email = _emailController.text.trim().toLowerCase();
    final purpose =
        flow.mode == AuthMode.signUp ? OtpPurpose.register : OtpPurpose.login;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        // Auto-submits once all 6 digits are filled in.
        OtpCodeBoxes(
          value: _otpCode,
          enabled: !flow.isLoading,
          onChanged: (code) {
            notifier.clearBanners();
            setState(() => _otpCode = code);
          },
          onCompleted: _submitOtpVerification,
        ),
        const SizedBox(height: 12),
        OtpResendBar(
          isLoading: flow.isLoading,
          onResend: () async {
            await notifier.requestOtp(
              email: email,
              purpose: purpose,
              advanceToVerifyStep: false,
            );
          },
        ),
        const SizedBox(height: 20),
        FluidPrimaryButton(
          label: 'Confirm Code',
          trailingIcon: Icons.verified_rounded,
          isLoading: flow.isLoading,
          onPressed: _otpCode.length == 6 ? _submitOtpVerification : null,
        ),
      ],
    );
  }

  /// PAGE 4: Password creation after first-time OTP signup verification.
  Widget _buildSetPasswordPage(AuthFlowState flow) {
    final notifier = ref.read(authFlowControllerProvider.notifier);
    final pass = _newPasswordController.text;
    final confirm = _confirmPasswordController.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FluidTextField(
          controller: _newPasswordController,
          label: 'Create Password',
          hint: 'At least 8 characters',
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: _obscureNewPassword,
          enabled: !flow.isLoading,
          onChanged: (_) {
            notifier.clearBanners();
            setState(() {});
          },
          suffixIcon: IconButton(
            icon: Icon(
              _obscureNewPassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
              color: AppColors.textSecondary,
            ),
            onPressed: () =>
                setState(() => _obscureNewPassword = !_obscureNewPassword),
          ),
        ),
        const SizedBox(height: 10),
        FluidTextField(
          controller: _confirmPasswordController,
          label: 'Confirm Password',
          hint: 'Re-enter your password',
          prefixIcon: Icons.verified_outlined,
          obscureText: _obscureConfirmPassword,
          textInputAction: TextInputAction.done,
          enabled: !flow.isLoading,
          onChanged: (_) {
            notifier.clearBanners();
            setState(() {});
          },
          onSubmitted: (_) => _submitSetPassword(),
          suffixIcon: IconButton(
            icon: Icon(
              _obscureConfirmPassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
              color: AppColors.textSecondary,
            ),
            onPressed: () => setState(
              () => _obscureConfirmPassword = !_obscureConfirmPassword,
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Live validation checklist showing password length, uppercase, symbol, and match status.
        PasswordStrengthChecklist(
          password: pass,
          confirmPassword: confirm,
        ),
        const SizedBox(height: 14),
        FluidPrimaryButton(
          label: 'Create Password & Enter Workspace',
          useDarkPill: true,
          isLoading: flow.isLoading,
          onPressed:
              (pass.length >= 8 && pass == confirm) ? _submitSetPassword : null,
        ),
      ],
    );
  }
}

/// Bottom-anchored card inviting university administrators to onboard their campus.
class _UniversityOnboardingCard extends StatelessWidget {
  final VoidCallback onTap;

  /// Creates the compact university onboarding banner card.
  const _UniversityOnboardingCard({required this.onTap});

  /// Builds the frosted onboarding prompt with campus icon, copy, and "Create Org" pill.
  @override
  Widget build(BuildContext context) {
    return FrostedGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      borderRadius: 20,
      tintColor: Colors.white.withValues(alpha: 0.94),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: const Icon(
                Icons.account_balance_rounded,
                color: AppColors.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Onboarding a university?',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 1),
                  Text(
                    'Create an organisation for your campus',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.textPrimary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'Create Org',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 13,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Left-side desktop showcase panel providing visual balance and quick onboarding context.
class _DesktopShowcasePanel extends StatelessWidget {
  final VoidCallback onCreateOrg;

  /// Creates the desktop hero showcase column alongside `LoginScreen`'s form card.
  const _DesktopShowcasePanel({required this.onCreateOrg});

  /// Builds the brand header, platform headline, three feature highlights, and org onboarding CTA.
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Brand lockup.
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            NorthstarLogo(size: 52, mode: NorthstarLogoMode.signature),
            SizedBox(width: 12),
            Text(
              'Northstar Workspace',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // Suite badge pill.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFDCE5F9)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_awesome_rounded,
                  size: 14, color: AppColors.primary),
              SizedBox(width: 6),
              Text(
                'Desktop & Mobile Campus Suite',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // Hero headline and subtitle.
        const Text(
          'Your entire campus workspace, unified.',
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.9,
            height: 1.12,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Sign in with your verified institutional email or Google account—or provision an isolated workspace for your university in three steps.',
          style: TextStyle(
            fontSize: 14.5,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        // Key workspace capabilities list.
        const _FeatureHighlightRow(
          icon: Icons.school_rounded,
          title: 'Smart Academics & AI Copilot',
          subtitle: 'Timetables, attendance tracking, notes, and Gmail sync.',
        ),
        const SizedBox(height: 12),
        const _FeatureHighlightRow(
          icon: Icons.forum_rounded,
          title: 'Real-Time Channels & Calls',
          subtitle: 'Campus channels, direct chats, and LiveKit voice/video.',
        ),
        const SizedBox(height: 12),
        const _FeatureHighlightRow(
          icon: Icons.verified_user_rounded,
          title: 'Multi-Tenant Campus Isolation',
          subtitle: 'Official domain verification keeps every college separate.',
        ),
        const SizedBox(height: 22),
        // Direct entry point to the 3-step university claim modal sheet.
        OutlinedButton.icon(
          onPressed: onCreateOrg,
          icon: const Icon(Icons.account_balance_rounded, size: 17),
          label: const Text('Onboard your university'),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.92),
            foregroundColor: AppColors.textPrimary,
            side: const BorderSide(color: Color(0xFFCBD5E1)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact glass-styled row highlighting a core feature on the desktop showcase panel.
class _FeatureHighlightRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  /// Creates a `_FeatureHighlightRow`.
  const _FeatureHighlightRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  /// Renders the icon container alongside the feature title and description.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
