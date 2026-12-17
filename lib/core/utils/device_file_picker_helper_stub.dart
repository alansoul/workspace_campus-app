// ============================================================================
// device_file_picker_helper_stub.dart
// Purpose: Shared `PickedDeviceFile` data class and non-IO (Web) fallback stub
//          for native file picking.
// Role in app: Default target for `device_file_picker_helper.dart` when
//              `dart.library.io` is unavailable, and type source for IO targets.
// ============================================================================

import 'dart:typed_data';

/// In-memory representation of a file selected from the user's device.
class PickedDeviceFile {
  /// File name including extension (e.g., `notes.pdf`).
  final String name;

  /// Raw binary contents of the picked file.
  final Uint8List bytes;

  /// Total size of `bytes` in bytes.
  final int sizeBytes;

  /// Creates an immutable `PickedDeviceFile` payload.
  const PickedDeviceFile({
    required this.name,
    required this.bytes,
    required this.sizeBytes,
  });
}

/// Fallback implementation used on non-IO platforms (such as Flutter Web).
Future<PickedDeviceFile?> pickDeviceFileNative({
  String dialogTitle = 'Select file to share',
  List<String> extensions = const [],
}) async {
  // No native dart:io picker is available here; return null safely.
  return null;
}
