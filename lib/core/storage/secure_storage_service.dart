// ============================================================================
// secure_storage_service.dart
// Purpose: Encrypted key-value storage wrapper for auth tokens and basic user
//          session metadata using `FlutterSecureStorage`.
// Role in app: Provided via `secureStorageProvider` and consumed by
//              `apiClientProvider`, `AuthInterceptor`, and auth/session flows.
// ============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Provides the app-wide `SecureStorageService` backed by platform-encrypted storage.
final secureStorageProvider = Provider<SecureStorageService>((ref) {
  // Use Android EncryptedSharedPreferences and iOS Keychain (accessible after first unlock).
  return SecureStorageService(const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  ));
});

/// Wrapper around `FlutterSecureStorage` for reading, writing, and wiping JWT
/// tokens and active user/university identifiers.
class SecureStorageService {
  final FlutterSecureStorage _storage;

  /// Creates a `SecureStorageService` wrapping the supplied `_storage` instance.
  SecureStorageService(this._storage);

  static const _accessTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _userIdKey = 'user_id';
  static const _universityIdKey = 'university_id';

  /// Persists `accessToken` and, when provided, updates `refreshToken`.
  Future<void> saveTokens({required String accessToken, String? refreshToken}) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    if (refreshToken != null) {
      await _storage.write(key: _refreshTokenKey, value: refreshToken);
    }
  }

  /// Reads the stored JWT access token, or `null` if not signed in.
  Future<String?> getAccessToken() async => await _storage.read(key: _accessTokenKey);

  /// Reads the stored refresh token used to renew expired access tokens.
  Future<String?> getRefreshToken() async => await _storage.read(key: _refreshTokenKey);

  /// Persists the signed-in `userId` and optional `universityId` metadata.
  Future<void> saveUserMetadata({required String userId, String? universityId}) async {
    await _storage.write(key: _userIdKey, value: userId);
    if (universityId != null) {
      await _storage.write(key: _universityIdKey, value: universityId);
    }
  }

  /// Reads the cached current user ID, or `null` if absent.
  Future<String?> getUserId() async => await _storage.read(key: _userIdKey);

  /// Reads the cached university ID for the active user, or `null` if unset.
  Future<String?> getUniversityId() async => await _storage.read(key: _universityIdKey);

  /// Deletes all securely stored credentials and user metadata (e.g., on logout or 401/403).
  Future<void> clearAll() async => await _storage.deleteAll();
}