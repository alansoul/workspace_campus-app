// ============================================================================
// external_url_helper.dart
// Purpose: Safe URL validation, normalization, external browser launching, and
//   authenticated file downloading for campus links and attachments.
// Role in app: Used across chat, notices, assignments, and profile screens so
//   external URLs and protected backend/Cloudinary files open or save reliably.
// ============================================================================

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/api_endpoints.dart';
import '../storage/secure_storage_service.dart';
import 'file_download_helper.dart';

/// Substrings identifying demo/placeholder links that must not be opened.
const _placeholderFragments = [
  'drive.google.com/example-',
  'example.com/',
  'example.org/',
  'placeholder.invalid',
];

/// Returns `true` if `raw` matches a known placeholder/demo URL fragment.
bool isPlaceholderExternalUrl(String raw) {
  final lower = raw.trim().toLowerCase();
  return _placeholderFragments.any(lower.contains);
}

/// Validates that `raw` is a non-empty `http` or `https` URL with a host
/// and is not a sample placeholder link.
bool isValidSafeHttpUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) return false;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return false;
  return uri.host.isNotEmpty && !isPlaceholderExternalUrl(trimmed);
}

/// Normalizes, authorizes, and opens `rawUrl` in an external application.
///
/// Relative `/api/...` paths are resolved against `ApiEndpoints.socketUrl`,
/// Cloudinary raw/PDF links are routed through the backend proxy, and protected
/// chat file routes receive the stored access token query parameter. Falls back
/// to copying the normalized URL to the clipboard if no browser can launch it.
Future<bool> openExternalUrlSafely(
  BuildContext context,
  String rawUrl, {
  String? label,
}) async {
  // Reject demo placeholder URLs early with an explanatory snackbar.
  final trimmed = rawUrl.trim();
  if (isPlaceholderExternalUrl(trimmed)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sample placeholder link (${label ?? "demo"}) — replace with a real URL or uploaded file.',
          ),
        ),
      );
    }
    return false;
  }

  // Normalize relative backend paths and bare hostnames into full URLs.
  var normalized = trimmed.startsWith('/api/')
      ? '${ApiEndpoints.socketUrl}$trimmed'
      : trimmed.startsWith('/')
          ? '${ApiEndpoints.baseUrl}$trimmed'
          : (trimmed.startsWith('http://') || trimmed.startsWith('https://'))
              ? trimmed
              : 'https://$trimmed';

  // Route Cloudinary raw/PDF uploads through the backend proxy so headers
  // and inline downloads behave consistently across platforms.
  final lower = normalized.toLowerCase();
  if ((lower.contains('res.cloudinary.com/') || lower.contains('cloudinary.com/')) &&
      (lower.contains('.pdf') || lower.contains('/raw/upload/'))) {
    normalized =
        '${ApiEndpoints.socketUrl}/api/chat/proxy-file?url=${Uri.encodeQueryComponent(normalized)}';
  }

  // Attach the stored JWT access token for authenticated backend file routes.
  if ((normalized.contains('/api/chat/files/') ||
          normalized.contains('/api/chat/proxy-file')) &&
      !normalized.contains('token=')) {
    try {
      final token = await SecureStorageService(
        const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
          iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
        ),
      ).getAccessToken();
      if (token != null && token.trim().isNotEmpty) {
        final sep = normalized.contains('?') ? '&' : '?';
        normalized = '$normalized${sep}token=${Uri.encodeQueryComponent(token.trim())}';
      }
    } catch (_) {
      // Ignore secure-storage read failures and proceed without token injection.
    }
  }

  // Verify the final normalized URI uses HTTP(S) and includes a valid host.
  final uri = Uri.tryParse(normalized);
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid or unsafe external URL.')),
      );
    }
    return false;
  }

  // Launch in an external browser/app when supported on this device.
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (launched) return true;
  } catch (_) {
    // Fall through to copy fallback snackbar
  }

  // Copy the URL to the clipboard when automatic browser launch fails.
  await Clipboard.setData(ClipboardData(text: normalized));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Could not open browser automatically. Copied URL: $normalized',
        ),
      ),
    );
  }
  return false;
}

/// Fetches file bytes via authenticated `dio` client and saves directly to
/// Downloads (Windows/Android/macOS/Linux), falling back to a signed
/// `?download=1` browser link on Web or if local file writing fails.
Future<bool> downloadCampusFileSafely(
  BuildContext context,
  Dio dio,
  String authorizedUrl, {
  String fileName = 'campus-document.pdf',
}) async {
  // Guard against empty or placeholder attachment URLs.
  final trimmed = authorizedUrl.trim();
  if (trimmed.isEmpty || isPlaceholderExternalUrl(trimmed)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No downloadable file is attached yet.')),
      );
    }
    return false;
  }

  // Primary path: stream file bytes with Dio and write locally on native targets.
  try {
    final res = await dio.get<List<int>>(
      trimmed,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = res.data;
    if (bytes != null && bytes.isNotEmpty) {
      final savedPath = await saveFileBytesLocally(fileName, bytes);
      if (savedPath != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved to $savedPath'),
            duration: const Duration(seconds: 4),
          ),
        );
        return true;
      }
    }
  } catch (_) {
    // Fall back to direct ?download=1 browser download below
  }

  // Fallback path (e.g., Flutter Web or failed write): trigger browser download.
  final isProxyOrFile =
      trimmed.contains('/api/chat/files/') ||
      trimmed.contains('/api/chat/proxy-file');
  final downloadUrl = isProxyOrFile
      ? (trimmed.contains('?') ? '$trimmed&download=1' : '$trimmed?download=1')
      : trimmed;
  if (!context.mounted) return false;
  return openExternalUrlSafely(context, downloadUrl, label: fileName);
}
