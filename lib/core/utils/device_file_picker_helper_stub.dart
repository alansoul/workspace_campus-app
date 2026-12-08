import 'dart:typed_data';

class PickedDeviceFile {
  final String name;
  final Uint8List bytes;
  final int sizeBytes;

  const PickedDeviceFile({
    required this.name,
    required this.bytes,
    required this.sizeBytes,
  });
}

Future<PickedDeviceFile?> pickDeviceFileNative({
  String dialogTitle = 'Select file to share',
  List<String> extensions = const [],
}) async {
  return null;
}
