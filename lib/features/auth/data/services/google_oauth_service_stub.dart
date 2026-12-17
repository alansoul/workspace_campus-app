// ============================================================================
// google_oauth_service_stub.dart
// Purpose: Web-safe stub for `GoogleOAuthService` when compiling without
//          `dart:io` (such as `flutter run -d web-server` UI previews).
// Role in app: Platform fallback selected via `google_oauth_service.dart`
//              so web builds compile cleanly without `HttpServer` or `AppLinks`.
// ============================================================================

/// Exception matching `google_oauth_service_io.dart` for OAuth cancellation.
class GoogleOAuthCancelledException implements Exception {
  /// Human-readable cancellation reason.
  final String message;

  /// Creates a `GoogleOAuthCancelledException` with an optional `message`.
  const GoogleOAuthCancelledException([
    this.message = 'Google sign-in was cancelled.',
  ]);

  /// Returns `message` when formatted as a string.
  @override
  String toString() => message;
}

/// Web-safe stub for `flutter run -d web-server` live UI previews where `dart:io`
/// loopback servers are unavailable.
class GoogleOAuthService {
  /// Always `false` in the web stub because no native OAuth listener runs here.
  bool get isInProgress => false;

  /// No-op cancellation hook matching the `dart:io` service API.
  void cancelPendingSignIn() {}

  /// Immediately throws an informative message explaining where Google OAuth is supported.
  Future<String> authenticateWithGoogle() async {
    throw Exception(
      'Google OAuth loopback is available in the native Android/Windows app or on the web portal (workspace-campus-web.vercel.app).',
    );
  }
}
