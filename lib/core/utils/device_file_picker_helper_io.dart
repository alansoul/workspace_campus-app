import 'dart:io';

import 'package:flutter/services.dart';

import 'device_file_picker_helper_stub.dart';

const MethodChannel _fileChannel = MethodChannel('com.northstar.campus/files');

Future<PickedDeviceFile?> pickDeviceFileNative({
  String dialogTitle = 'Select file to share',
  List<String> extensions = const [],
}) async {
  if (Platform.isAndroid) {
    try {
      final raw = await _fileChannel.invokeMethod<dynamic>('pickFile', {
        'extensions': extensions,
      });
      if (raw is Map) {
        final name = raw['name']?.toString().trim();
        final bytes = raw['bytes'];
        if (name != null && name.isNotEmpty && bytes is Uint8List && bytes.isNotEmpty) {
          return PickedDeviceFile(
            name: name,
            bytes: bytes,
            sizeBytes: bytes.lengthInBytes,
          );
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  if (Platform.isWindows) {
    try {
      final safeTitle = dialogTitle.replaceAll("'", "''");
      final extFilter = extensions.isNotEmpty
          ? '${extensions.map((e) => '*.$e').join(';')}|${extensions.map((e) => '*.$e').join(';')}|All files (*.*)|*.*'
          : 'Documents & Media (*.pdf;*.doc;*.docx;*.xls;*.xlsx;*.ppt;*.pptx;*.txt;*.csv;*.zip;*.png;*.jpg;*.jpeg;*.mp4;*.mp3)|*.pdf;*.doc;*.docx;*.xls;*.xlsx;*.ppt;*.pptx;*.txt;*.csv;*.zip;*.png;*.jpg;*.jpeg;*.mp4;*.mp3|All files (*.*)|*.*';
      final psScript = '''
Add-Type -AssemblyName System.Windows.Forms | Out-Null
\$dlg = New-Object System.Windows.Forms.OpenFileDialog
\$dlg.Title = '$safeTitle'
\$dlg.Filter = '${extFilter.replaceAll("'", "''")}'
\$dlg.Multiselect = \$false
if (\$dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
  Write-Output \$dlg.FileName
}
''';
      final res = await Process.run(
        'powershell.exe',
        ['-NoProfile', '-STA', '-Command', psScript],
      ).timeout(const Duration(minutes: 5));
      if (res.exitCode != 0) return null;
      final pickedPath = res.stdout.toString().trim().split(RegExp(r'\r?\n')).last.trim();
      if (pickedPath.isEmpty) return null;
      final file = File(pickedPath);
      if (!await file.exists()) return null;
      final stat = await file.stat();
      if (stat.size > 50 * 1024 * 1024) {
        throw Exception('File exceeds 50 MB limit.');
      }
      final bytes = await file.readAsBytes();
      final name = file.uri.pathSegments.isNotEmpty
          ? file.uri.pathSegments.last
          : 'attachment.bin';
      return PickedDeviceFile(
        name: name,
        bytes: bytes,
        sizeBytes: bytes.lengthInBytes,
      );
    } catch (e) {
      rethrow;
    }
  }

  return null;
}
