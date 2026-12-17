// ============================================================================
// file_download_helper_io.dart
// Purpose: Native `dart:io` filesystem implementation for saving downloaded files.
// Role in app: Loaded on Android, iOS, Windows, macOS, and Linux via
//   `file_download_helper.dart` to persist attachment bytes to Downloads.
// ============================================================================

import 'dart:io';

/// Sanitizes `fileName` and writes `bytes` to the first writable Downloads
/// directory (falling back to the system temp directory), returning the path
/// or `null` if every candidate location fails.
Future<String?> saveFileBytesLocally(String fileName, List<int> bytes) async {
  // Strip filesystem-reserved and control characters so writes work on all OSes.
  final sanitized = fileName
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
      .trim();
  final safeName = sanitized.isEmpty ? 'campus-document.pdf' : sanitized;

  // Build ordered list of platform Downloads folders, ending with system temp.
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

  // Try each candidate directory until one exists and accepts the write.
  for (final dirPath in candidateDirs) {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        continue;
      }
      var target = File('$dirPath${Platform.pathSeparator}$safeName');
      // Append a millisecond timestamp if a file with the same name exists.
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
