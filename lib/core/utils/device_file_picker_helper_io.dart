// ============================================================================
// device_file_picker_helper_io.dart
// Purpose: Native `dart:io` file picker bridge for Android (`MethodChannel`)
//          and Windows (PowerShell `OpenFileDialog`).
// Role in app: Conditionally imported by `device_file_picker_helper.dart` on
//              mobile/desktop IO targets so Web builds stay `dart:io`-free.
// ============================================================================

import 'dart:io';

import 'package:flutter/services.dart';

import 'device_file_picker_helper_stub.dart';

/// Platform channel handled by native Android code for document/file selection.
const MethodChannel _fileChannel = MethodChannel('com.northstar.campus/files');

/// Opens a native file picker on Android or Windows and returns a `PickedDeviceFile`,
/// or `null` if cancelled or running on an unsupported IO platform.
Future<PickedDeviceFile?> pickDeviceFileNative({
  String dialogTitle = 'Select file to share',
  List<String> extensions = const [],
}) async {
  // Android: delegate to native Activity/Intent picker over MethodChannel.
  if (Platform.isAndroid) {
    try {
      final raw = await _fileChannel.invokeMethod<dynamic>('pickFile', {
        'extensions': extensions,
      });
      // Validate that native code returned both a filename and non-empty byte buffer.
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
      // Treat platform channel cancellations or errors as no file selected.
      return null;
    }
    return null;
  }

  // Windows desktop: launch a WinForms `OpenFileDialog` via PowerShell without extra plugins.
  if (Platform.isWindows) {
    try {
      // Escape single quotes before interpolating into the single-quoted PowerShell script.
      final safeTitle = dialogTitle.replaceAll("'", "''");
      // Build WinForms filter string (`Label|pattern|All files (*.*)|*.*`).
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
      // `-STA` (Single-Threaded Apartment) is required by Windows Forms file dialogs.
      final res = await Process.run(
        'powershell.exe',
        ['-NoProfile', '-STA', '-Command', psScript],
      ).timeout(const Duration(minutes: 5));
      if (res.exitCode != 0) return null;
      // Read the selected file path from the last trimmed stdout line.
      final pickedPath = res.stdout.toString().trim().split(RegExp(r'\r?\n')).last.trim();
      if (pickedPath.isEmpty) return null;
      final file = File(pickedPath);
      if (!await file.exists()) return null;
      final stat = await file.stat();
      // Reject oversized attachments before loading all bytes into memory.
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
      // Propagate validation errors (e.g., 50 MB limit) so the caller can notify the user.
      rethrow;
    }
  }

  // Fallback for other IO platforms (e.g., macOS/Linux) not wired here.
  return null;
}
