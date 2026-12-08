import 'device_file_picker_helper_stub.dart' show PickedDeviceFile;
import 'device_file_picker_helper_stub.dart'
    if (dart.library.io) 'device_file_picker_helper_io.dart' as impl;

export 'device_file_picker_helper_stub.dart' show PickedDeviceFile;

Future<PickedDeviceFile?> pickDeviceFile({
  String dialogTitle = 'Select file to share',
  List<String> extensions = const [],
}) {
  return impl.pickDeviceFileNative(
    dialogTitle: dialogTitle,
    extensions: extensions,
  );
}
