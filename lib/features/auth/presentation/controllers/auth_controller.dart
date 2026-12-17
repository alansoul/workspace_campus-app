// ============================================================================
// auth_controller.dart
// Purpose: Riverpod controllers managing global authenticated session state
//          (`AuthController`) and multi-step login/signup/OTP flow state
//          (`AuthFlowController`).
// Role in app: State-management bridge between `AuthRepository` and the app
//              shell / `LoginScreen` / onboarding sheets.
// ============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/auth_repository.dart';
import '../../data/models/auth_models.dart';
import '../../data/models/user_model.dart';
import '../../data/services/auth_api_service.dart';
import '../../data/services/google_oauth_service.dart';

/// Global authenticated session provider watched by the app shell.
final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<UserModel?>>((ref) {
  return AuthController(
    ref.watch(authRepositoryProvider),
    ref.watch(authApiServiceProvider),
  );
});

/// Scoped UI action controller for multi-page login, signup, OTP, OAuth, and recovery.
final authFlowControllerProvider =
    StateNotifierProvider<AuthFlowController, AuthFlowState>((ref) {
  return AuthFlowController(
    ref.watch(authRepositoryProvider),
    ref.read(authControllerProvider.notifier),
  );
});

/// Holds the global authenticated `UserModel?` session state (`loading` during
/// startup token checks, `data(user)` when signed in, `data(null)` when signed out).
class AuthController extends StateNotifier<AsyncValue<UserModel?>> {
  final AuthRepository _repo;
  final AuthApiService _api;

  /// Starts in `AsyncValue.loading()` and immediately checks for a saved session.
  AuthController(this._repo, this._api) : super(const AsyncValue.loading()) {
    checkInitialSession();
  }

  /// Attempts to restore the signed-in user profile using stored tokens on startup.
  Future<void> checkInitialSession() async {
    try {
      final user = await _repo.getProfile();
      state = AsyncValue.data(user);
    } catch (_) {
      // Fall back to logged-out state so the user is cleanly shown `LoginScreen`.
      state = const AsyncValue.data(null);
    }
  }

  /// Updates the active session immediately after login, OTP, OAuth, or org claim.
  void setAuthenticatedUser(UserModel user) {
    state = AsyncValue.data(user);
  }

  /// Updates the cached `avatarUrl` in memory (clearing it when empty/whitespace).
  void setAvatarUrl(String? avatarUrl) {
    final current = state.valueOrNull;
    if (current == null) return;
    final clean = avatarUrl?.trim() ?? '';
    state = AsyncValue.data(
      current.copyWith(
        avatarUrl: clean.isEmpty ? null : clean,
        clearAvatar: clean.isEmpty,
      ),
    );
  }

  /// Sends profile edits to `/auth/me` and refreshes `state`; returns an error string on failure.
  Future<String?> updateProfileFields(Map<String, dynamic> payload) async {
    try {
      final data = await _api.updateProfile(payload);
      final userJson = data?['user'];
      if (userJson is Map<String, dynamic>) {
        state = AsyncValue.data(UserModel.fromJson(userJson));
      }
      return null;
    } catch (e) {
      return AuthApiService.extractErrorMessage(
        e,
        fallback: 'Could not update profile.',
      );
    }
  }

  /// Switches the user's active workspace mode (`FREELANCER`/`CLIENT`) and updates state.
  Future<String?> switchWorkspaceMode(String mode) async {
    try {
      final updated = await _repo.switchWorkspaceMode(mode);
      if (updated != null) {
        state = AsyncValue.data(updated);
      } else {
        // Optimistically update the local mode if the API didn't echo the full user object.
        final current = state.valueOrNull;
        if (current != null) {
          state = AsyncValue.data(current.copyWith(activeWorkspaceMode: mode));
        }
      }
      return null;
    } catch (e) {
      return AuthApiService.extractErrorMessage(
        e,
        fallback: 'Could not switch workspace mode.',
      );
    }
  }

  /// Confirms linking a secondary campus email and refreshes the authenticated user.
  Future<UserModel> verifyLinkCampus({
    required String institutionalEmail,
    required String otp,
  }) async {
    final user = await _repo.verifyLinkCampus(
      institutionalEmail: institutionalEmail,
      otp: otp,
    );
    state = AsyncValue.data(user);
    return user;
  }

  /// Unlinks the user's secondary campus email and updates the global session state.
  Future<UserModel> unlinkCampus() async {
    final user = await _repo.unlinkCampus();
    state = AsyncValue.data(user);
    return user;
  }

  /// Signs in directly with email/password and stores the authenticated user in `state`.
  Future<void> login(String email, String password) async {
    final user = await _repo.login(email: email, password: password);
    state = AsyncValue.data(user);
  }

  /// Clears server and local session state and transitions back to `data(null)`.
  Future<void> logout() async {
    state = const AsyncValue.loading();
    await _repo.logout();
    state = const AsyncValue.data(null);
  }
}

/// Top-level authentication intent toggled on Page 1 of `LoginScreen`.
enum AuthMode {
  /// Existing user signing into an existing account.
  signIn,

  /// New user registering and verifying a new account.
  signUp,
}

/// Selected verification method on Page 2 (`AuthStep.authMethod`).
enum AuthMethod {
  /// Traditional email + password sign-in.
  password,

  /// Passwordless 6-digit email OTP sign-in.
  otp,
}

/// Ordered pages/steps rendered inside `LoginScreen`'s `AnimatedSwitcher`.
enum AuthStep {
  /// Page 1: Email (and Full Name on Register) + Google OAuth entry point.
  credentials,

  /// Page 2: Choose between Password entry and sending a login OTP code.
  authMethod,

  /// Page 3: 6-digit OTP verification code input.
  verifyOtp,

  /// Page 4: First-time password setup after OTP verification.
  setPassword,

  /// Sub-flow: Multi-step password reset via email OTP.
  forgotPassword,
}

/// Immutable UI state snapshot consumed by `LoginScreen` and auth step widgets.
class AuthFlowState {
  final AuthMode mode;
  final AuthMethod method;
  final AuthStep step;
  final bool isLoading;
  final bool isGoogleLoading;
  final bool isResolvingDomain;
  final DomainResolution? domainResolution;
  final String? errorMessage;
  final String? infoMessage;

  /// Creates an `AuthFlowState` with sign-in defaults on the credentials step.
  const AuthFlowState({
    this.mode = AuthMode.signIn,
    this.method = AuthMethod.password,
    this.step = AuthStep.credentials,
    this.isLoading = false,
    this.isGoogleLoading = false,
    this.isResolvingDomain = false,
    this.domainResolution,
    this.errorMessage,
    this.infoMessage,
  });

  /// Returns an updated state copy. Use `clear*` flags to explicitly reset
  /// nullable `domainResolution`, `errorMessage`, or `infoMessage` to `null`.
  AuthFlowState copyWith({
    AuthMode? mode,
    AuthMethod? method,
    AuthStep? step,
    bool? isLoading,
    bool? isGoogleLoading,
    bool? isResolvingDomain,
    DomainResolution? domainResolution,
    bool clearDomainResolution = false,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AuthFlowState(
      mode: mode ?? this.mode,
      method: method ?? this.method,
      step: step ?? this.step,
      isLoading: isLoading ?? this.isLoading,
      isGoogleLoading: isGoogleLoading ?? this.isGoogleLoading,
      isResolvingDomain: isResolvingDomain ?? this.isResolvingDomain,
      domainResolution: clearDomainResolution
          ? null
          : (domainResolution ?? this.domainResolution),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

/// Orchestrates the multi-step authentication wizard (`LoginScreen`), domain
/// validation, OTP verification, password setup/reset, and campus claiming.
class AuthFlowController extends StateNotifier<AuthFlowState> {
  final AuthRepository _repo;
  final AuthController _sessionController;
  // Tracks the latest email queried so stale async domain responses are ignored.
  String _lastResolvedEmail = '';

  /// Creates an `AuthFlowController` connected to `AuthRepository` and the global session.
  AuthFlowController(this._repo, this._sessionController)
      : super(const AuthFlowState());

  /// Switches between `AuthMode.signIn` and `AuthMode.signUp`, resetting to Page 1.
  void switchMode(AuthMode mode) {
    state = state.copyWith(
      mode: mode,
      method: mode == AuthMode.signUp ? AuthMethod.otp : AuthMethod.password,
      step: AuthStep.credentials,
      clearError: true,
      clearInfo: true,
    );
  }

  /// Switches between `AuthMethod.password` and `AuthMethod.otp` on Page 2.
  void switchMethod(AuthMethod method) {
    state = state.copyWith(
      method: method,
      clearError: true,
      clearInfo: true,
    );
  }

  /// Resets cached domain lookup state when the email input becomes incomplete.
  void clearDomainResolution() {
    _lastResolvedEmail = '';
    if (state.domainResolution != null || state.isResolvingDomain) {
      state = state.copyWith(
        clearDomainResolution: true,
        isResolvingDomain: false,
      );
    }
  }

  /// Navigates directly to `step` and optionally displays an informational notice.
  void goToStep(AuthStep step, {String? infoMessage}) {
    state = state.copyWith(
      step: step,
      clearError: true,
      infoMessage: infoMessage,
      clearInfo: infoMessage == null,
    );
  }

  /// Dismisses active error and info feedback banners as the user edits inputs.
  void clearBanners() {
    state = state.copyWith(clearError: true, clearInfo: true);
  }

  /// Displays a client-side form validation error banner without calling the API.
  void setValidationError(String message) {
    state = state.copyWith(errorMessage: message, clearInfo: true);
  }

  /// Resolves the email's domain and account status, guarding against out-of-order responses.
  Future<DomainResolution?> resolveDomain(String email) async {
    final trimmed = email.trim().toLowerCase();
    final parts = trimmed.split('@');
    if (parts.length != 2 || !parts[1].contains('.')) {
      clearDomainResolution();
      return null;
    }

    _lastResolvedEmail = trimmed;
    state = state.copyWith(isResolvingDomain: true);
    try {
      final result = await _repo.resolveDomain(trimmed);
      // Discard result if the user typed a different email while the request was in flight.
      if (_lastResolvedEmail != trimmed) return state.domainResolution;
      state = state.copyWith(
        domainResolution: result,
        isResolvingDomain: false,
      );
      return result;
    } catch (e) {
      if (_lastResolvedEmail != trimmed) return state.domainResolution;
      // Record a recoverable network error so the UI lets the user retry on Continue.
      final err = DomainResolution(
        allowed: false,
        isRegistered: false,
        isNetworkError: true,
        errorMessage: AuthApiService.extractErrorMessage(
          e,
          fallback:
              'Unable to verify email domain right now. Tap Continue to retry.',
        ),
      );
      state = state.copyWith(
        domainResolution: err,
        isResolvingDomain: false,
      );
      return err;
    }
  }

  /// Resolves domain & user identity, then advances smoothly to Page 2 (or Register OTP).
  Future<void> continueFromEmail({
    required String email,
    String? fullName,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty || !normalized.contains('@')) {
      setValidationError('Please enter a valid email address.');
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    // Reuse the debounced resolution if it already matches the submitted email.
    DomainResolution? res;
    if (state.domainResolution == null || _lastResolvedEmail != normalized) {
      res = await resolveDomain(normalized);
    } else {
      res = state.domainResolution;
    }

    if (res == null || !res.allowed) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: res?.errorMessage ??
            'Only @gmail.com or admin-registered campus domains are allowed.',
      );
      return;
    }

    if (state.mode == AuthMode.signUp) {
      final cleanName = fullName?.trim() ?? '';
      if (cleanName.length < 2) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Please enter your full name.',
        );
        return;
      }

      // If a full password-protected account already exists, smoothly guide to Sign In.
      if (res.accountExists == true && res.hasPassword == true) {
        state = state.copyWith(
          isLoading: false,
          mode: AuthMode.signIn,
          method: AuthMethod.password,
          step: AuthStep.authMethod,
          infoMessage:
              'Account already exists! Enter your password or OTP to sign in.',
        );
        return;
      }

      await requestOtp(email: normalized, purpose: OtpPurpose.register);
      return;
    }

    // Login path: if account doesn't exist yet on Gmail, guide cleanly to Register
    if (res.accountExists == false && res.isGmail) {
      state = state.copyWith(
        isLoading: false,
        mode: AuthMode.signUp,
        method: AuthMethod.otp,
        step: AuthStep.credentials,
        infoMessage: 'No account found for $normalized. Create one below.',
      );
      return;
    }

    // Route directly to OTP if account has no password yet, otherwise AuthMethod page
    final preferredMethod =
        (res.accountExists == true && res.hasPassword == false)
            ? AuthMethod.otp
            : AuthMethod.password;

    state = state.copyWith(
      isLoading: false,
      method: preferredMethod,
      step: AuthStep.authMethod,
    );
  }

  /// Signs in with `email` and `password`, translating passwordless-account errors cleanly.
  Future<bool> signInWithPassword({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    try {
      final user = await _repo.login(email: email, password: password);
      state = state.copyWith(isLoading: false);
      _sessionController.setAuthenticatedUser(user);
      return true;
    } catch (e) {
      final raw = AuthApiService.extractErrorMessage(
        e,
        fallback: 'Invalid email or password.',
      );
      // Guide users who registered via Google/OTP (without a password) to use OTP instead.
      final friendly = RegExp(r'no password', caseSensitive: false).hasMatch(raw)
          ? 'No password set yet. Switch to OTP Code to verify and create one.'
          : raw;
      state = state.copyWith(isLoading: false, errorMessage: friendly);
      return false;
    }
  }

  /// Initiates Google OAuth sign-in and updates the global session upon callback completion.
  Future<bool> signInWithGoogle() async {
    state = state.copyWith(
      isGoogleLoading: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      final user = await _repo.loginWithGoogle();
      // Guard state updates if the screen was disposed while the browser was open.
      if (!mounted) return false;
      state = state.copyWith(isGoogleLoading: false);
      _sessionController.setAuthenticatedUser(user);
      return true;
    } on GoogleOAuthCancelledException {
      // User cancellation is normal behavior; stop loading without showing an error banner.
      if (!mounted) return false;
      state = state.copyWith(isGoogleLoading: false);
      return false;
    } catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isGoogleLoading: false,
        errorMessage: AuthApiService.extractErrorMessage(
          e,
          fallback: 'Google sign-in failed. Please try again.',
        ),
      );
      return false;
    }
  }

  /// Cancels an active Google OAuth browser wait and clears the loading spinner.
  void cancelGoogleSignIn() {
    _repo.cancelGoogleSignIn();
    if (state.isGoogleLoading) {
      state = state.copyWith(isGoogleLoading: false);
    }
  }

  /// Requests a 6-digit OTP email and optionally advances to `AuthStep.verifyOtp`.
  /// Pass `advanceToVerifyStep: false` when resending from inside Page 3.
  Future<bool> requestOtp({
    required String email,
    required OtpPurpose purpose,
    bool advanceToVerifyStep = true,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    try {
      final msg = await _repo.requestOtp(email: email, purpose: purpose);
      state = state.copyWith(
        isLoading: false,
        step: advanceToVerifyStep ? AuthStep.verifyOtp : state.step,
        infoMessage: msg ?? '6-digit verification code sent to $email.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: AuthApiService.extractErrorMessage(
          e,
          fallback: 'Failed to send verification code.',
        ),
      );
      return false;
    }
  }

  /// Verifies a 6-digit `otp`, routing either to initial password setup or into the app.
  Future<bool> verifyOtp({
    required String email,
    required String otp,
    String? fullName,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    try {
      final result = await _repo.verifyOtp(
        email: email,
        otp: otp,
        fullName: fullName,
      );

      // New or passwordless accounts must create a password before entering the workspace.
      if (result.requiresPasswordSetup) {
        state = state.copyWith(
          isLoading: false,
          step: AuthStep.setPassword,
          infoMessage:
              result.message ?? 'Email verified! Create your password below.',
        );
        return true;
      }

      state = state.copyWith(isLoading: false);
      _sessionController.setAuthenticatedUser(result.user);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: AuthApiService.extractErrorMessage(
          e,
          fallback: 'Invalid or expired verification code.',
        ),
      );
      return false;
    }
  }

  /// Saves the newly created password after OTP verification and signs the user in.
  Future<bool> completePasswordSetup({
    required String email,
    required String password,
    String? fullName,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    try {
      final user = await _repo.setPassword(
        email: email,
        password: password,
        fullName: fullName,
      );
      state = state.copyWith(isLoading: false);
      _sessionController.setAuthenticatedUser(user);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: AuthApiService.extractErrorMessage(
          e,
          fallback: 'Failed to save password.',
        ),
      );
      return false;
    }
  }

  /// Resets a forgotten password via OTP and signs the user into the global session.
  Future<bool> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true, clearInfo: true);
    try {
      final user = await _repo.resetPassword(
        email: email,
        otp: otp,
        newPassword: newPassword,
      );
      state = state.copyWith(isLoading: false);
      _sessionController.setAuthenticatedUser(user);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: AuthApiService.extractErrorMessage(
          e,
          fallback: 'Failed to reset password.',
        ),
      );
      return false;
    }
  }

  /// Requests a university-onboarding OTP; throws a readable `Exception` for the modal sheet.
  Future<String?> requestUniversityOtp({
    required String email,
    required String domain,
  }) async {
    try {
      return await _repo.requestUniversityOtp(email: email, domain: domain);
    } catch (e) {
      throw Exception(
        AuthApiService.extractErrorMessage(
          e,
          fallback: 'Unable to send domain verification OTP.',
        ),
      );
    }
  }

  /// Claims a new university workspace and immediately authenticates the admin user.
  Future<UserModel> claimUniversity(UniversityClaimRequest request) async {
    try {
      final user = await _repo.claimUniversity(request);
      _sessionController.setAuthenticatedUser(user);
      return user;
    } catch (e) {
      throw Exception(
        AuthApiService.extractErrorMessage(
          e,
          fallback: 'Failed to register university workspace.',
        ),
      );
    }
  }
}
