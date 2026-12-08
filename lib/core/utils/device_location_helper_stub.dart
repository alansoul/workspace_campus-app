class PlatformLocationResult {
  final double lat;
  final double lng;
  final double? accuracyMeters;
  final String source;

  const PlatformLocationResult({
    required this.lat,
    required this.lng,
    this.accuracyMeters,
    required this.source,
  });
}

Future<PlatformLocationResult?> detectNativePlatformLocation() async {
  return null;
}
