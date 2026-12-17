// ============================================================================
// device_file_picker_helper.dart
// Purpose: Platform-agnostic facade for picking an attachment file from the
//          user's device (`PickedDeviceFile`).
// Role in app: Imported by chat, assignment, and upload UI; routes via
//              conditional import to native IO (Android/Windows) or web stub.
// ============================================================================

// Re-export `PickedDeviceFile` from the stub so all targets share one return type,
// while selecting the `dart:io` implementation only when `dart.library.io` exists.
import 'device_file_picker_helper_stub.dart' show PickedDeviceFile;
import 'device_file_picker_helper_stub.dart'
    if (dart.library.io) 'device_file_picker_helper_io.dart' as impl;

export 'device_file_picker_helper_stub.dart' show PickedDeviceFile;

/// Prompts the user to select a single file from the device and returns its
/// bytes and metadata, or `null` if cancelled or unsupported on the platform.
///
/// `dialogTitle` sets the picker window title on desktop, and `extensions`
/// optionally restricts selectable file extensions (without leading dots).
Future<PickedDeviceFile?> pickDeviceFile({
  String dialogTitle = 'Select file to share',
  List<String> extensions = const [],
}) {
  return impl.pickDeviceFileNative(
    dialogTitle: dialogTitle,
    extensions: extensions,
  );
}
