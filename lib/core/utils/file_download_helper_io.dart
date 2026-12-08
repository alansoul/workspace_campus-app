import 'dart:io';

Future<String?> saveFileBytesLocally(String fileName, List<int> bytes) async {
  final sanitized = fileName
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
      .trim();
  final safeName = sanitized.isEmpty ? 'campus-document.pdf' : sanitized;

  final candidateDirs = <String>[];
  if (Platform.isWindows) {
    final userProfile = Platform.environment['USERPROFILE'];
    if (userProfile != null && userProfile.isNotEmpty) {
      candidateDirs.add('$userProfile\\Downloads');
    }
  } else if (Platform.isAndroid) {
    candidateDirs.add('/storage/emulated/0/Download');
  } else {
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      candidateDirs.add('$home/Downloads');
    }
  }
  candidateDirs.add(Directory.systemTemp.path);

  for (final dirPath in candidateDirs) {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        continue;
      }
      var target = File('$dirPath${Platform.pathSeparator}$safeName');
      if (await target.exists()) {
        final ts = DateTime.now().millisecondsSinceEpoch;
        final dot = safeName.lastIndexOf('.');
        final stem = dot > 0 ? safeName.substring(0, dot) : safeName;
        final ext = dot > 0 ? safeName.substring(dot) : '';
        target = File('$dirPath${Platform.pathSeparator}${stem}_$ts$ext');
      }
      await target.writeAsBytes(bytes, flush: true);
      return target.path;
    } catch (_) {
      // Try next writable location
    }
  }
  return null;
}
