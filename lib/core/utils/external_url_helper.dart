import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'file_download_helper.dart';

const _placeholderFragments = [
  'drive.google.com/example-',
  'example.com/',
  'example.org/',
  'placeholder.invalid',
];

bool isPlaceholderExternalUrl(String raw) {
  final lower = raw.trim().toLowerCase();
  return _placeholderFragments.any(lower.contains);
}

bool isValidSafeHttpUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) return false;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return false;
  return uri.host.isNotEmpty && !isPlaceholderExternalUrl(trimmed);
}

Future<bool> openExternalUrlSafely(
  BuildContext context,
  String rawUrl, {
  String? label,
}) async {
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

  final normalized =
      (trimmed.startsWith('http://') || trimmed.startsWith('https://'))
      ? trimmed
      : 'https://$trimmed';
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

  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (launched) return true;
  } catch (_) {
    // Fall through to copy fallback snackbar
  }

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

/// Fetches file bytes via authenticated Dio client and saves directly to
/// Downloads (Windows/Android), falling back to a signed ?download=1 browser link.
Future<bool> downloadCampusFileSafely(
  BuildContext context,
  Dio dio,
  String authorizedUrl, {
  String fileName = 'campus-document.pdf',
}) async {
  final trimmed = authorizedUrl.trim();
  if (trimmed.isEmpty || isPlaceholderExternalUrl(trimmed)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No downloadable file is attached yet.')),
      );
    }
    return false;
  }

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

  final downloadUrl = trimmed.contains('/api/chat/files/')
      ? (trimmed.contains('?') ? '$trimmed&download=1' : '$trimmed?download=1')
      : trimmed;
  if (!context.mounted) return false;
  return openExternalUrlSafely(context, downloadUrl, label: fileName);
}
