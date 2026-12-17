// ============================================================================
// google_oauth_service.dart
// Purpose: Platform-conditional bridge and Riverpod provider for Google OAuth.
// Role in app: Imported by `AuthRepository` and `AuthController`; resolves to
//              `google_oauth_service_io.dart` on mobile/desktop or
//              `google_oauth_service_stub.dart` on web previews.
// ============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
// Conditional import: use `dart:io` deep-link/loopback OAuth on native targets,
// falling back to the web-safe stub when compiling without `dart.library.io`.
import 'google_oauth_service_stub.dart'
    if (dart.library.io) 'google_oauth_service_io.dart';

// Re-export the selected platform implementation so callers only import this file.
export 'google_oauth_service_stub.dart'
    if (dart.library.io) 'google_oauth_service_io.dart';

/// Riverpod provider exposing the active platform's `GoogleOAuthService`.
final googleOAuthServiceProvider = Provider<GoogleOAuthService>((ref) {
  return GoogleOAuthService();
});
