// ============================================================================
// device_location_helper.dart
// Purpose: Cross-platform location detection (native GPS/Windows Location with
//          IP-geolocation fallback), coordinate validation, and map URL parsing.
// Role in app: Used by Circle location sharing and map link helpers across
//              Android, Windows desktop, and Web builds.
// ============================================================================

import 'package:dio/dio.dart';

// Conditionally load the `dart:io` platform bridge on Android/Windows, or stub elsewhere.
import 'device_location_helper_stub.dart'
    if (dart.library.io) 'device_location_helper_io.dart'
    as platform_loc;

/// Resolved geographic coordinate fix along with source and optional place labels.
class DeviceLocationFix {
  /// Latitude in decimal degrees (`-90`..`90`).
  final double lat;

  /// Longitude in decimal degrees (`-180`..`180`).
  final double lng;

  /// Estimated horizontal accuracy radius in meters, if reported by the OS.
  final double? accuracyMeters;

  /// Origin of the fix (e.g., `android_gps`, `windows_location`, or `network_ip`).
  final String source;

  /// Optional short display title (populated by network IP lookup).
  final String? suggestedLabel;

  /// Optional human-readable city/region/country summary.
  final String? suggestedAddress;

  /// Creates an immutable `DeviceLocationFix`.
  const DeviceLocationFix({
    required this.lat,
    required this.lng,
    this.accuracyMeters,
    required this.source,
    this.suggestedLabel,
    this.suggestedAddress,
  });
}

/// Validates that `lat` and `lng` are finite numbers within WGS-84 world bounds.
bool isValidLatLng(double lat, double lng) {
  return lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180;
}

/// Builds a sanitized `https://www.google.com/maps?q=lat,lng` URI rounded to 6 decimals.
Uri buildSafeGoogleMapsUri(double lat, double lng) {
  // Replace NaN/Infinite inputs with 0.0 so URI construction never fails.
  final safeLat = lat.isFinite ? lat.toStringAsFixed(6) : '0.0';
  final safeLng = lng.isFinite ? lng.toStringAsFixed(6) : '0.0';
  return Uri.https('www.google.com', '/maps', {'q': '$safeLat,$safeLng'});
}

/// Extracts validated `(lat, lng)` coordinates from raw coordinate pairs or
/// common Google Maps / OpenStreetMap URLs, returning `null` if unparseable.
({double lat, double lng})? parseCoordinatesOrMapUrl(String? rawInput) {
  final raw = (rawInput ?? '').trim();
  if (raw.isEmpty) return null;

  // 1. Direct coordinate text such as "28.6139, 77.2090" or "28.6139 77.2090".
  final direct = RegExp(
    r'^\s*(-?\d{1,2}(?:\.\d+)?)\s*[,;\s]\s*(-?\d{1,3}(?:\.\d+)?)\s*$',
  ).firstMatch(raw);
  if (direct != null) {
    final lat = double.tryParse(direct.group(1)!);
    final lng = double.tryParse(direct.group(2)!);
    if (lat != null && lng != null && isValidLatLng(lat, lng)) {
      return (
        lat: double.parse(lat.toStringAsFixed(6)),
        lng: double.parse(lng.toStringAsFixed(6)),
      );
    }
  }

  // 2. Google Maps pinned place token (`!3d<lat>!4d<lng>`).
  final bang = RegExp(r'!3d(-?\d{1,2}\.\d+)!4d(-?\d{1,3}\.\d+)')
      .firstMatch(raw);
  if (bang != null) {
    final lat = double.tryParse(bang.group(1)!);
    final lng = double.tryParse(bang.group(2)!);
    if (lat != null && lng != null && isValidLatLng(lat, lng)) {
      return (
        lat: double.parse(lat.toStringAsFixed(6)),
        lng: double.parse(lng.toStringAsFixed(6)),
      );
    }
  }

  // 3. Google Maps viewport center token (`@<lat>,<lng>`).
  final atMatch = RegExp(r'@(-?\d{1,2}(?:\.\d+)?),\s*(-?\d{1,3}(?:\.\d+)?)')
      .firstMatch(raw);
  if (atMatch != null) {
    final lat = double.tryParse(atMatch.group(1)!);
    final lng = double.tryParse(atMatch.group(2)!);
    if (lat != null && lng != null && isValidLatLng(lat, lng)) {
      return (
        lat: double.parse(lat.toStringAsFixed(6)),
        lng: double.parse(lng.toStringAsFixed(6)),
      );
    }
  }

  // 4. Full HTTP/HTTPS map links carrying coordinates in query params or hash fragments.
  final uri = Uri.tryParse(raw);
  if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
    // Check common coordinate query parameters (`q`, `query`, `ll`, `sll`, `center`).
    for (final key in ['q', 'query', 'll', 'sll', 'center']) {
      final val = uri.queryParameters[key];
      if (val != null) {
        final inner = RegExp(
          r'(-?\d{1,2}(?:\.\d+)?)\s*,\s*(-?\d{1,3}(?:\.\d+)?)',
        ).firstMatch(val);
        if (inner != null) {
          final lat = double.tryParse(inner.group(1)!);
          final lng = double.tryParse(inner.group(2)!);
          if (lat != null && lng != null && isValidLatLng(lat, lng)) {
            return (
              lat: double.parse(lat.toStringAsFixed(6)),
              lng: double.parse(lng.toStringAsFixed(6)),
            );
          }
        }
      }
    }
    // Check OpenStreetMap marker query params (`mlat` & `mlon`).
    final mlat = double.tryParse(uri.queryParameters['mlat'] ?? '');
    final mlon = double.tryParse(uri.queryParameters['mlon'] ?? '');
    if (mlat != null && mlon != null && isValidLatLng(mlat, mlon)) {
      return (
        lat: double.parse(mlat.toStringAsFixed(6)),
        lng: double.parse(mlon.toStringAsFixed(6)),
      );
    }
    // Check OpenStreetMap hash fragment (`#map=zoom/lat/lng`).
    final hash = RegExp(r'map=\d+/(-?\d{1,2}(?:\.\d+)?)/(-?\d{1,3}(?:\.\d+)?)')
        .firstMatch(uri.fragment);
    if (hash != null) {
      final lat = double.tryParse(hash.group(1)!);
      final lng = double.tryParse(hash.group(2)!);
      if (lat != null && lng != null && isValidLatLng(lat, lng)) {
        return (
          lat: double.parse(lat.toStringAsFixed(6)),
          lng: double.parse(lng.toStringAsFixed(6)),
        );
      }
    }
  }

  return null;
}

/// Detects the current device location, preferring native OS location services
/// and falling back to coarse IP geolocation via `ipwho.is` when `dio` is given.
Future<DeviceLocationFix?> detectDeviceLocation({Dio? dio}) async {
  // Prefer high-accuracy native platform fix (Android GPS/fused or Windows Location).
  final nativeFix = await platform_loc.detectNativePlatformLocation();
  if (nativeFix != null && isValidLatLng(nativeFix.lat, nativeFix.lng)) {
    return DeviceLocationFix(
      lat: double.parse(nativeFix.lat.toStringAsFixed(6)),
      lng: double.parse(nativeFix.lng.toStringAsFixed(6)),
      accuracyMeters: nativeFix.accuracyMeters,
      source: nativeFix.source,
    );
  }

  // Fallback: query coarse IP-based location when native GPS/OS location is unavailable.
  if (dio != null) {
    try {
      final res = await dio.get<dynamic>(
        'https://ipwho.is/',
        options: Options(
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
        ),
      );
      final data = res.data;
      if (data is Map && data['success'] != false) {
        final lat = (data['latitude'] as num?)?.toDouble();
        final lng = (data['longitude'] as num?)?.toDouble();
        if (lat != null && lng != null && isValidLatLng(lat, lng)) {
          final city = data['city']?.toString().trim() ?? '';
          final region = data['region']?.toString().trim() ?? '';
          final country = data['country']?.toString().trim() ?? '';
          final area = [
            city,
            region,
            country,
          ].where((s) => s.isNotEmpty).join(', ');
          // Round IP-derived coordinates to 5 decimals and build a friendly label.
          return DeviceLocationFix(
            lat: double.parse(lat.toStringAsFixed(5)),
            lng: double.parse(lng.toStringAsFixed(5)),
            source: 'network_ip',
            suggestedLabel: city.isNotEmpty
                ? 'My Location ($city)'
                : 'My Current Location',
            suggestedAddress: area.isNotEmpty
                ? area
                : 'Detected via network location',
          );
        }
      }
    } catch (_) {
      // Offline / blocked IP geolocation fallback
    }
  }

  return null;
}
