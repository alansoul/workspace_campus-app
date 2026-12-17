// ============================================================================
// file_download_helper.dart
// Purpose: Cross-platform facade for saving downloaded file bytes locally.
// Role in app: Routes `saveFileBytesLocally` through Dart conditional imports
//   to either the `dart:io` filesystem helper (desktop/mobile) or the no-op
//   web stub, called by `external_url_helper.dart`.
// ============================================================================

import 'file_download_helper_stub.dart'
    if (dart.library.io) 'file_download_helper_io.dart' as impl;

/// Saves raw `bytes` under a sanitized `fileName` on supported native
/// platforms and returns the saved file path, or `null` when unsupported.
Future<String?> saveFileBytesLocally(String fileName, List<int> bytes) {
  return impl.saveFileBytesLocally(fileName, bytes);
}
