// ============================================================================
// google_oauth_service_io.dart
// Purpose: Native (`dart:io`) Google OAuth implementation using custom deep links
//          on Android/iOS and an ephemeral localhost HTTP server on desktop.
// Role in app: Platform bridge selected via `google_oauth_service.dart` when
//              `dart.library.io` is available.
// ============================================================================

import 'dart:async';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/api_endpoints.dart';

/// Exception thrown when a pending Google OAuth flow is cancelled or times out.
class GoogleOAuthCancelledException implements Exception {
  /// Human-readable cancellation reason shown or handled by the auth controller.
  final String message;

  /// Creates a `GoogleOAuthCancelledException` with an optional custom `message`.
  const GoogleOAuthCancelledException([
    this.message = 'Google sign-in was cancelled.',
  ]);

  /// Returns `message` when formatted as a string.
  @override
  String toString() => message;
}

/// Handles browser-based Google OAuth via `northstar://auth/callback` deep links
/// on Android/iOS and a localhost loopback server on Desktop platforms.
class GoogleOAuthService {
  // Custom URL scheme registered in AndroidManifest / Info.plist for mobile redirects.
  static const String _mobileCallbackUri = 'northstar://auth/callback';

  // Active handles tracked so `cancelPendingSignIn` can cleanly abort an in-flight login.
  HttpServer? _activeServer;
  StreamSubscription<Uri>? _activeLinkSubscription;
  Completer<String>? _activeCompleter;

  /// Returns true while waiting for the browser OAuth callback to complete.
  bool get isInProgress =>
      _activeCompleter != null && !_activeCompleter!.isCompleted;

  /// Cancels any active Google OAuth attempt and tears down open listeners/servers.
  void cancelPendingSignIn() {
    final completer = _activeCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(const GoogleOAuthCancelledException());
    }
    _activeLinkSubscription?.cancel();
    _activeLinkSubscription = null;
    _activeServer?.close(force: true);
    _activeServer = null;
  }

  /// Starts browser-based Google OAuth using the appropriate native callback mechanism
  /// (deep link on mobile, localhost loopback server on desktop) and returns the JWT token.
  Future<String> authenticateWithGoogle() async {
    // Ensure any stale OAuth session is aborted before starting a new flow.
    cancelPendingSignIn();

    if (Platform.isAndroid || Platform.isIOS) {
      return _authenticateViaDeepLink();
    }
    return _authenticateViaLoopbackServer();
  }

  /// Opens the external browser on Android/iOS and awaits the `northstar://auth/callback` URI.
  Future<String> _authenticateViaDeepLink() async {
    final appLinks = AppLinks();
    final completer = Completer<String>();
    _activeCompleter = completer;

    // Subscribe to incoming deep links BEFORE launching the browser so fast callbacks aren't missed.
    final subscription = appLinks.uriLinkStream.listen((uri) {
      if (uri.scheme != 'northstar' ||
          uri.host != 'auth' ||
          uri.path != '/callback') {
        return;
      }

      final token = uri.queryParameters['token'];
      final error = uri.queryParameters['error'];

      if (!completer.isCompleted) {
        if (token != null && token.isNotEmpty) {
          completer.complete(token);
        } else {
          completer.completeError(
            Exception(error ?? 'Google authentication was cancelled.'),
          );
        }
      }
    });
    _activeLinkSubscription = subscription;

    try {
      final authUri = Uri.parse(
        '${ApiEndpoints.baseUrl}${ApiEndpoints.googleOAuth}',
      ).replace(queryParameters: {'redirect_uri': _mobileCallbackUri});

      // Launch the system browser (not an in-app WebView) as required by Google OAuth policy.
      final launched = await launchUrl(
        authUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw Exception('Could not open browser for Google sign-in.');
      }

      // Fail gracefully with a timeout if the user abandons the browser tab.
      return await completer.future.timeout(
        const Duration(minutes: 2),
        onTimeout: () => throw const GoogleOAuthCancelledException(
          'Google sign-in timed out. Please try again.',
        ),
      );
    } finally {
      // Always clean up the deep-link listener and clear references if this attempt is still current.
      await subscription.cancel();
      if (identical(_activeLinkSubscription, subscription)) {
        _activeLinkSubscription = null;
      }
      if (identical(_activeCompleter, completer)) _activeCompleter = null;
    }
  }

  /// Binds an ephemeral local HTTP server on `127.0.0.1` for Desktop OAuth redirects.
  Future<String> _authenticateViaLoopbackServer() async {
    // Port `0` lets the OS pick an available ephemeral loopback port automatically.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _activeServer = server;
    final callbackUrl = 'http://127.0.0.1:${server.port}/callback';
    final completer = Completer<String>();
    _activeCompleter = completer;

    late final StreamSubscription<HttpRequest> subscription;
    subscription = server.listen((request) async {
      // Ignore secondary browser requests (like `/favicon.ico`).
      if (request.uri.path != '/callback') {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final token = request.uri.queryParameters['token'];
      final error = request.uri.queryParameters['error'];

      // Respond with a clean HTML confirmation page so the user can close the browser tab.
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.html;
      request.response.write(_buildCallbackHtml(success: token != null));
      await request.response.close();

      if (!completer.isCompleted) {
        if (token != null && token.isNotEmpty) {
          completer.complete(token);
        } else {
          completer.completeError(
            Exception(error ?? 'Google authentication was cancelled.'),
          );
        }
      }
    });

    try {
      final authUri = Uri.parse(
        '${ApiEndpoints.baseUrl}${ApiEndpoints.googleOAuth}',
      ).replace(queryParameters: {'redirect_uri': callbackUrl});

      final launched = await launchUrl(
        authUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw Exception('Could not open browser for Google sign-in.');
      }

      // Abort after 2 minutes if the user never completes sign-in in the browser.
      return await completer.future.timeout(
        const Duration(minutes: 2),
        onTimeout: () => throw const GoogleOAuthCancelledException(
          'Google sign-in timed out. Please try again.',
        ),
      );
    } finally {
      // Shut down the local HTTP server immediately after receiving the callback or timing out.
      await subscription.cancel();
      await server.close(force: true);
      if (identical(_activeServer, server)) _activeServer = null;
      if (identical(_activeCompleter, completer)) _activeCompleter = null;
    }
  }

  /// Generates the HTML landing page shown in the browser after desktop OAuth redirects back.
  static String _buildCallbackHtml({required bool success}) {
    final title = success ? 'Signed in to Northstar' : 'Sign-in cancelled';
    final body = success
        ? 'Authentication succeeded. You can close this tab and return to Northstar Workspace.'
        : 'Google sign-in was not completed. Please return to the app to retry.';
    return '''
<!doctype html>
<html>
  <head><meta charset="utf-8"><title>$title</title></head>
  <body style="font-family:system-ui,-apple-system,sans-serif;display:grid;place-items:center;min-height:90vh;background:#f4f7ff;color:#0f172a;">
    <div style="background:#fff;padding:32px 36px;border-radius:20px;box-shadow:0 12px 32px rgba(15,23,42,0.08);text-align:center;max-width:380px;">
      <h2 style="margin:0 0 8px;">$title</h2>
      <p style="margin:0;color:#475569;font-size:14px;line-height:1.5;">$body</p>
    </div>
  </body>
</html>
''';
  }
}
