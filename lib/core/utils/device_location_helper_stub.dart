// ============================================================================
// device_location_helper_stub.dart
// Purpose: Fallback stub for native platform location detection on non-IO targets.
// Role in app: Selected via conditional import when dart:io native channels
//   are unavailable (such as Flutter Web), returning null so callers fall back
//   to browser geolocation or manual selection.
// ============================================================================

/// Coordinates and metadata returned by a native platform location lookup.
class PlatformLocationResult {
  /// Latitude in decimal degrees.
  final double lat;

  /// Longitude in decimal degrees.
  final double lng;

  /// Estimated horizontal accuracy in meters, if reported by the platform.
  final double? accuracyMeters;

  /// Label describing the provider or mechanism that supplied the fix.
  final String source;

  /// Creates an immutable native platform location result.
  const PlatformLocationResult({
    required this.lat,
    required this.lng,
    this.accuracyMeters,
    required this.source,
  });
}

/// Attempts native platform location detection; always returns `null` on stub
/// (non-IO) targets where native platform channels are unavailable.
Future<PlatformLocationResult?> detectNativePlatformLocation() async {
  // Stub target has no native dart:io / platform channel implementation.
  return null;
}
