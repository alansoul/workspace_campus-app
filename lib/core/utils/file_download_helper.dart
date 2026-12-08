import 'file_download_helper_stub.dart'
    if (dart.library.io) 'file_download_helper_io.dart' as impl;

Future<String?> saveFileBytesLocally(String fileName, List<int> bytes) {
  return impl.saveFileBytesLocally(fileName, bytes);
}
