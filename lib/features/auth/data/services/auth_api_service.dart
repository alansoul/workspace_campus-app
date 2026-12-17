// ============================================================================
// auth_api_service.dart
// Purpose: Pure HTTP client wrapper for authentication, proof-of-work OTP
//          challenges, university onboarding, campus linking, and error parsing.
// Role in app: Network layer inside `features/auth/data`; consumed by
//              `AuthRepository` and `AuthController` via `authApiServiceProvider`.
// ============================================================================

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../models/auth_models.dart';

/// Riverpod provider supplying the `AuthApiService` wired to the shared `Dio` client.
final authApiServiceProvider = Provider<AuthApiService>((ref) {
  return AuthApiService(ref.watch(apiClientProvider));
});

/// Pure HTTP client wrapper for IAM authentication and university onboarding.
class AuthApiService {
  final Dio _dio;

  /// Creates an `AuthApiService` using the configured `Dio` HTTP client.
  AuthApiService(this._dio);

  /// Queries `/auth/resolve-domain` to check if an email/domain belongs to Gmail
  /// or a registered campus tenant and returns safe account status flags.
  Future<Map<String, dynamic>> resolveDomain(String emailOrDomain) async {
    final normalized = emailOrDomain.trim().toLowerCase();
    // Extract the domain portion when a full email is provided, or pass raw domain text.
    final domain =
        normalized.contains('@') ? normalized.split('@').last : normalized;
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.resolveDomain,
      queryParameters: {'email': normalized, 'domain': domain},
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Authenticates an existing user via email and password.
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.login,
      data: {
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Requests a 6-digit OTP code for `email` and `purpose`, solving a lightweight
  /// proof-of-work challenge automatically when no web `turnstileToken` is supplied.
  Future<Map<String, dynamic>> requestOtp({
    required String email,
    required OtpPurpose purpose,
    String? turnstileToken,
  }) async {
    String? challengeToken;
    String? challengeSolution;

    // Native mobile/desktop apps don't run Cloudflare Turnstile widgets, so we
    // request a short SHA-256 proof-of-work challenge from the server instead.
    if (turnstileToken == null || turnstileToken.isEmpty) {
      final challengeResp =
          await _dio.get<Map<String, dynamic>>(ApiEndpoints.otpChallenge);
      final challengeData = challengeResp.data ?? <String, dynamic>{};
      challengeToken = challengeData['challengeToken'] as String?;
      final nonce = challengeData['nonce'] as String?;
      final difficulty = (challengeData['difficulty'] as int?) ?? 3;
      if (challengeToken != null && nonce != null) {
        challengeSolution = _solveChallenge(nonce, difficulty);
      }
    }

    // Send the OTP request with either the Turnstile token or the solved native challenge.
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.requestOtp,
      data: {
        'email': email.trim().toLowerCase(),
        'purpose': purpose.apiValue,
        if (turnstileToken != null && turnstileToken.isNotEmpty)
          'turnstileToken': turnstileToken,
        'nativeChallengeToken': ?challengeToken,
        'nativeChallengeSolution': ?challengeSolution,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Brute-forces a counter such that `sha256("$nonce:$counter")` starts with
  /// `difficulty` leading zeroes (clamped 1..5 to bound mobile CPU work).
  static String _solveChallenge(String nonce, int difficulty) {
    final prefix = '0' * difficulty.clamp(1, 5);
    var counter = 0;
    while (true) {
      final digest =
          sha256.convert(utf8.encode('$nonce:$counter')).toString();
      if (digest.startsWith(prefix)) {
        return counter.toString();
      }
      counter += 1;
    }
  }

  /// Verifies a 6-digit `otp` code for `email` (optionally setting `fullName` on signup).
  Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
    String? fullName,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.verifyOtp,
      data: {
        'email': email.trim().toLowerCase(),
        'otp': otp.trim(),
        if (fullName != null && fullName.trim().isNotEmpty)
          'fullName': fullName.trim(),
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Sets the initial account password after first-time OTP verification.
  Future<Map<String, dynamic>> setPassword({
    required String email,
    required String password,
    String? fullName,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.setPassword,
      data: {
        'email': email.trim().toLowerCase(),
        'password': password,
        if (fullName != null && fullName.trim().isNotEmpty)
          'fullName': fullName.trim(),
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Completes a password reset using the verified `otp` and `newPassword`.
  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.resetPassword,
      data: {
        'email': email.trim().toLowerCase(),
        'otp': otp.trim(),
        'newPassword': newPassword,
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Requests a domain-verification OTP sent to a prospective university admin email.
  Future<Map<String, dynamic>> requestUniversityOtp({
    required String email,
    required String domain,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.requestUniversityOtp,
      data: {
        'email': email.trim().toLowerCase(),
        'domains': [UniversityClaimRequest.cleanDomain(domain)],
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Creates and claims a new university organisation workspace using `request`.
  Future<Map<String, dynamic>> claimUniversity(
    UniversityClaimRequest request,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.claimUniversity,
      data: request.toJson(),
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Fetches the authenticated user's profile from `/auth/me`.
  Future<Map<String, dynamic>?> getProfile() async {
    final response = await _dio.get<Map<String, dynamic>>(ApiEndpoints.me);
    return response.data;
  }

  /// Updates editable profile fields (`fullName`, `bio`, `skills`, etc.) on `/auth/me`.
  Future<Map<String, dynamic>?> updateProfile(
    Map<String, dynamic> payload,
  ) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      ApiEndpoints.me,
      data: payload,
    );
    return response.data;
  }

  /// Persists the user's active workspace mode (`FREELANCER`, `CLIENT`, etc.).
  Future<Map<String, dynamic>?> switchWorkspaceMode(String mode) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.switchWorkspaceMode,
      data: {'mode': mode},
    );
    return response.data;
  }

  /// Invalidates the current session on the server.
  Future<void> logout() async {
    await _dio.post<void>(ApiEndpoints.logout);
  }

  /// Sends a verification OTP to link an institutional email to an existing account.
  Future<Map<String, dynamic>> requestLinkCampus(
    String institutionalEmail,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.campusLinkRequest,
      data: {'institutionalEmail': institutionalEmail.trim().toLowerCase()},
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Verifies the OTP and links `institutionalEmail` to the signed-in user.
  Future<Map<String, dynamic>> verifyLinkCampus({
    required String institutionalEmail,
    required String otp,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.campusLinkVerify,
      data: {
        'institutionalEmail': institutionalEmail.trim().toLowerCase(),
        'otp': otp.trim(),
      },
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Unlinks the user's secondary institutional campus email from their account.
  Future<Map<String, dynamic>> unlinkCampus() async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.campusUnlink,
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Returns all secondary email addresses linked to the current account.
  Future<Map<String, dynamic>> listLinkedEmails() async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.linkedEmails,
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Sends an OTP to attach an additional linked email address.
  Future<Map<String, dynamic>> requestAddLinkedEmail(String email) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.linkedEmailsRequest,
      data: {'email': email.trim().toLowerCase()},
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Confirms adding a linked email address using its 6-digit `otp`.
  Future<Map<String, dynamic>> verifyAddLinkedEmail({
    required String email,
    required String otp,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.linkedEmailsVerify,
      data: {'email': email.trim().toLowerCase(), 'otp': otp.trim()},
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Removes a previously linked email entry by its `emailId`.
  Future<Map<String, dynamic>> removeLinkedEmail(String emailId) async {
    final response = await _dio.delete<Map<String, dynamic>>(
      ApiEndpoints.removeLinkedEmail(emailId),
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Extracts readable error text from NestJS JSON responses or Dio failures.
  static String extractErrorMessage(
    Object error, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    if (error is DioException) {
      // NestJS validation pipes may return `message` as either a List<String> or a String.
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final message = data['message'];
        if (message is List && message.isNotEmpty) {
          return message.map((item) => item.toString()).join('\n');
        }
        if (message is String && message.trim().isNotEmpty) {
          return message;
        }
      }
      // Translate low-level timeout and offline Dio errors into user-friendly guidance.
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Server is waking up or timed out. Please try again.';
      }
      if (error.type == DioExceptionType.connectionError) {
        return 'Unable to reach server. Check your internet connection.';
      }
    }
    // Strip the redundant "Exception: " prefix from standard Dart exceptions.
    final text = error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    return text.trim().isEmpty ? fallback : text;
  }
}
