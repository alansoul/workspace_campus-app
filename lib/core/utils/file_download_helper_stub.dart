// ============================================================================
// file_download_helper_stub.dart
// Purpose: Non-IO stub for local file byte persistence (e.g., Flutter Web).
// Role in app: Selected by `file_download_helper.dart` when `dart:io` is
//   unavailable so downloads fall back to browser-triggered `?download=1` URLs.
// ============================================================================

/// Stub implementation of `saveFileBytesLocally` for non-IO platforms;
/// always returns `null` so callers fall back to a browser download link.
Future<String?> saveFileBytesLocally(String fileName, List<int> bytes) async {
  // Web and non-IO platforms cannot write directly to local Downloads folders.
  return null;
}
