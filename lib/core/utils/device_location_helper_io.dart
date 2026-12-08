import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'device_location_helper_stub.dart';

const _locationChannel = MethodChannel('com.northstar.campus/location');

Future<PlatformLocationResult?> detectNativePlatformLocation() async {
  if (Platform.isAndroid) {
    try {
      final raw = await _locationChannel
          .invokeMethod<dynamic>('getCurrentLocation')
          .timeout(const Duration(seconds: 9));
      if (raw is Map) {
        final lat = (raw['lat'] as num?)?.toDouble();
        final lng = (raw['lng'] as num?)?.toDouble();
        final acc = (raw['accuracy'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          return PlatformLocationResult(
            lat: lat,
            lng: lng,
            accuracyMeters: acc,
            source: (raw['source'] ?? 'android_gps').toString(),
          );
        }
      }
    } catch (_) {
      return null;
    }
  }

  if (Platform.isWindows) {
    try {
      // Query Windows Location Services via .NET GeoCoordinateWatcher cleanly without native CMake plugins.
      const script = r'''
Add-Type -AssemblyName System.Device
$w = New-Object System.Device.Location.GeoCoordinateWatcher
$w.Start()
for ($i = 0; $i -lt 20; $i++) {
  if ($w.Status -eq 'Ready' -and -not $w.Position.Location.IsUnknown) { break }
  Start-Sleep -Milliseconds 250
}
$loc = $w.Position.Location
$w.Stop()
if (-not $loc.IsUnknown) {
  @{ lat = $loc.Latitude; lng = $loc.Longitude; accuracy = $loc.HorizontalAccuracy } | ConvertTo-Json -Compress
}
''';
      final result = await Process.run('powershell.exe', [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        script,
      ]).timeout(const Duration(seconds: 7));
      final out = result.stdout.toString().trim();
      if (result.exitCode == 0 && out.startsWith('{')) {
        final decoded = jsonDecode(out);
        if (decoded is Map) {
          final lat = (decoded['lat'] as num?)?.toDouble();
          final lng = (decoded['lng'] as num?)?.toDouble();
          final acc = (decoded['accuracy'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            return PlatformLocationResult(
              lat: lat,
              lng: lng,
              accuracyMeters: (acc != null && !acc.isNaN && acc.isFinite)
                  ? acc
                  : null,
              source: 'windows_location',
            );
          }
        }
      }
    } catch (_) {
      return null;
    }
  }

  return null;
}
