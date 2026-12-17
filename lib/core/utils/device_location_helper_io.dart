// ============================================================================
// device_location_helper_io.dart
// Purpose: Native `dart:io` location bridge for Android (`MethodChannel`) and
//          Windows desktop (`.NET` `GeoCoordinateWatcher` via PowerShell).
// Role in app: Conditionally imported by `device_location_helper.dart` on
//              IO targets before falling back to IP geolocation.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'device_location_helper_stub.dart';

/// Platform channel handled by native Android code to query GPS/network location.
const _locationChannel = MethodChannel('com.northstar.campus/location');

/// Attempts to obtain a native OS location fix on Android or Windows, returning
/// `null` on timeout, denied permissions, or unsupported platforms.
Future<PlatformLocationResult?> detectNativePlatformLocation() async {
  // Android: invoke the native location channel with a 9-second timeout.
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
      // Fall back silently so `detectDeviceLocation` can try IP geolocation.
      return null;
    }
  }

  // Windows desktop: poll System.Device.Location.GeoCoordinateWatcher (up to 5s inside PS).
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
      // Only parse when PowerShell exited cleanly and emitted a JSON object.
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
              // Guard against NaN/Infinity accuracy values occasionally emitted by Windows Location.
              accuracyMeters: (acc != null && !acc.isNaN && acc.isFinite)
                  ? acc
                  : null,
              source: 'windows_location',
            );
          }
        }
      }
    } catch (_) {
      // Ignore PowerShell/location-service failures so IP fallback can run.
      return null;
    }
  }

  return null;
}
