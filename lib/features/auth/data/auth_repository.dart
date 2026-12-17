// ============================================================================
// auth_repository.dart
// Purpose: Coordinates authentication API calls, secure token persistence,
//          and Google OAuth flows into typed models for the UI controllers.
// Role in app: Data-layer repository consumed by `AuthController` and
//              `AuthFlowController` via `authRepositoryProvider`.
// ============================================================================

import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/storage/secure_storage_service.dart';
import 'models/auth_models.dart';
import 'models/user_model.dart';
import 'services/auth_api_service.dart';
import 'services/google_oauth_service.dart';

/// Riverpod provider that supplies the shared `AuthRepository` instance.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(authApiServiceProvider),
    ref.watch(secureStorageProvider),
    ref.watch(googleOAuthServiceProvider),
  );
});

/// Single data-layer entry point for login, OTP flows, Google OAuth,
/// university onboarding, campus email linking, and session persistence.
class AuthRepository {
  final AuthApiService _api;
  final SecureStorageService _storage;
  final GoogleOAuthService _googleOAuth;

  /// Creates an `AuthRepository` backed by HTTP, secure storage, and OAuth services.
  AuthRepository(this._api, this._storage, this._googleOAuth);

  // Consumer email providers blocked up front to avoid unnecessary API calls;
  // only @gmail.com (for individual accounts) or registered campus domains pass.
  static const Set<String> _blockedPersonalDomains = {
    'yahoo.com',
    'outlook.com',
    'hotmail.com',
    'icloud.com',
    'aol.com',
    'protonmail.com',
    'mailinator.com',
    'tempmail.com',
    'yopmail.com',
  };

  /// Checks whether `email` belongs to Gmail or an admin-registered campus domain
  /// and safely looks up existing account metadata without revealing passwords.
  Future<DomainResolution> resolveDomain(String email) async {
    // Normalize email casing/whitespace and ensure it has a valid `local@domain.tld` shape.
    final cleanEmail = email.trim().toLowerCase();
    final parts = cleanEmail.split('@');
    if (parts.length != 2 || !parts[1].contains('.')) {
      return const DomainResolution(allowed: false, isRegistered: false);
    }

    // Reject unsupported personal email providers locally before calling the backend.
    final domain = parts[1];
    if (_blockedPersonalDomains.contains(domain)) {
      return DomainResolution(
        allowed: false,
        isRegistered: false,
        isGmail: false,
        isUniversity: false,
        domain: domain,
        errorMessage:
            'Only @gmail.com or admin-registered campus domains are allowed.',
      );
    }

    try {
      // Query the backend to resolve university metadata and account existence.
      final raw = await _api.resolveDomain(cleanEmail);
      final parsed = DomainResolution.fromJson(raw);
      if (!parsed.allowed) {
        return DomainResolution(
          allowed: false,
          isRegistered: false,
          isGmail: false,
          isUniversity: true,
          domain: domain,
          errorMessage:
              'This university domain is not registered by an administrator.',
        );
      }
      return parsed;
    } catch (_) {
      // Fallback for transient network errors: Gmail is always an allowed personal domain,
      // whereas university domains still require server verification so we rethrow.
      if (domain == 'gmail.com') {
        return const DomainResolution(
          allowed: true,
          isRegistered: true,
          isGmail: true,
          isUniversity: false,
          domain: 'gmail.com',
        );
      }
      rethrow;
    }
  }

  /// Signs in with `email` and `password`, persisting the returned session locally.
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final data = await _api.login(email: email, password: password);
    return _persistSessionFromPayload(data);
  }

  /// Launches Google OAuth, saves the received access token, fetches the user
  /// profile, and persists session metadata (clearing tokens if profile lookup fails).
  Future<UserModel> loginWithGoogle() async {
    final accessToken = await _googleOAuth.authenticateWithGoogle();
    await _storage.saveTokens(accessToken: accessToken);
    // Load the user profile using the newly stored token; roll back on failure.
    final user = await getProfile();
    if (user == null) {
      await _storage.clearAll();
      throw Exception('Failed to load Google account profile.');
    }
    await _storage.saveUserMetadata(
      userId: user.id,
      universityId: user.universityId,
    );
    return user;
  }

  /// Aborts any active Google OAuth deep-link or loopback listener.
  void cancelGoogleSignIn() {
    _googleOAuth.cancelPendingSignIn();
  }

  /// Requests a 6-digit OTP email for `purpose` (login, registration, or reset).
  Future<String?> requestOtp({
    required String email,
    required OtpPurpose purpose,
    String? turnstileToken,
  }) async {
    final data = await _api.requestOtp(
      email: email,
      purpose: purpose,
      turnstileToken: turnstileToken,
    );
    return data['message'] as String?;
  }

  /// Verifies an `otp` code for `email` and either prompts for initial password
  /// setup or persists a full authenticated session.
  Future<OtpVerificationResult> verifyOtp({
    required String email,
    required String otp,
    String? fullName,
  }) async {
    final data = await _api.verifyOtp(
      email: email,
      otp: otp,
      fullName: fullName,
    );
    final requiresPasswordSetup =
        data['requiresPasswordSetup'] as bool? ?? false;

    final userJson = data['user'] as Map<String, dynamic>?;
    if (userJson == null) {
      throw Exception('Authentication response did not include user profile.');
    }

    // Only persist auth tokens once the account does not still need initial password setup.
    final user = requiresPasswordSetup
        ? UserModel.fromJson(userJson)
        : await _persistSessionFromPayload(data);

    return OtpVerificationResult(
      user: user,
      requiresPasswordSetup: requiresPasswordSetup,
      message: data['message'] as String?,
    );
  }

  /// Completes initial password setup after OTP verification and persists the session.
  Future<UserModel> setPassword({
    required String email,
    required String password,
    String? fullName,
  }) async {
    final data = await _api.setPassword(
      email: email,
      password: password,
      fullName: fullName,
    );
    return _persistSessionFromPayload(data);
  }

  /// Resets a forgotten password using the verified `otp` and persists the new session.
  Future<UserModel> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final data = await _api.resetPassword(
      email: email,
      otp: otp,
      newPassword: newPassword,
    );
    return _persistSessionFromPayload(data);
  }

  /// Sends a domain-ownership OTP to an institutional admin `email` for `domain`.
  Future<String?> requestUniversityOtp({
    required String email,
    required String domain,
  }) async {
    final data = await _api.requestUniversityOtp(email: email, domain: domain);
    return data['message'] as String?;
  }

  /// Submits a verified `UniversityClaimRequest` and persists the new admin session.
  Future<UserModel> claimUniversity(UniversityClaimRequest request) async {
    final data = await _api.claimUniversity(request);
    return _persistSessionFromPayload(data);
  }

  /// Fetches the currently signed-in profile, returning `null` if unauthenticated or offline.
  Future<UserModel?> getProfile() async {
    try {
      final data = await _api.getProfile();
      final userData = data?['user'] as Map<String, dynamic>?;
      if (userData == null) return null;
      return UserModel.fromJson(userData);
    } catch (_) {
      // Return null silently so app startup / session checks fall back to the login screen.
      return null;
    }
  }

  /// Persists a workspace mode switch (`FREELANCER`, `CLIENT`, etc.) and returns the updated user.
  Future<UserModel?> switchWorkspaceMode(String mode) async {
    final data = await _api.switchWorkspaceMode(mode);
    final userData = data?['user'] as Map<String, dynamic>?;
    if (userData != null) {
      return UserModel.fromJson(userData);
    }
    return null;
  }

  /// Confirms linking a secondary campus email via OTP and updates stored session state.
  Future<UserModel> verifyLinkCampus({
    required String institutionalEmail,
    required String otp,
  }) async {
    final data = await _api.verifyLinkCampus(
      institutionalEmail: institutionalEmail,
      otp: otp,
    );
    return _persistSessionFromPayload(data);
  }

  /// Unlinks the user's secondary institutional campus email and updates stored session state.
  Future<UserModel> unlinkCampus() async {
    final data = await _api.unlinkCampus();
    return _persistSessionFromPayload(data);
  }

  /// Notifies the backend of logout and always clears local tokens/metadata in `finally`.
  Future<void> logout() async {
    try {
      await _api.logout();
    } finally {
      // Always wipe local credentials even if the network logout request fails.
      await _storage.clearAll();
    }
  }

  /// Parses `UserModel` from an auth API payload and writes tokens + IDs to secure storage.
  Future<UserModel> _persistSessionFromPayload(
    Map<String, dynamic> data,
  ) async {
    final userData = data['user'] as Map<String, dynamic>?;
    if (userData == null) {
      throw Exception('Invalid session payload returned by server.');
    }
    final user = UserModel.fromJson(userData);

    // Backend responses may return `accessToken` or legacy `token`; store whichever is present.
    final accessToken =
        (data['accessToken'] as String?) ?? (data['token'] as String?);
    final refreshToken = data['refreshToken'] as String?;
    if (accessToken != null && accessToken.isNotEmpty) {
      await _storage.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
    }

    // Cache user and tenant IDs locally for quick access across app features.
    await _storage.saveUserMetadata(
      userId: user.id,
      universityId: user.universityId,
    );

    return user;
  }
}
