import 'package:dio/dio.dart';

import 'device_location_helper_stub.dart'
    if (dart.library.io) 'device_location_helper_io.dart'
    as platform_loc;

class DeviceLocationFix {
  final double lat;
  final double lng;
  final double? accuracyMeters;
  final String source;
  final String? suggestedLabel;
  final String? suggestedAddress;

  const DeviceLocationFix({
    required this.lat,
    required this.lng,
    this.accuracyMeters,
    required this.source,
    this.suggestedLabel,
    this.suggestedAddress,
  });
}

bool isValidLatLng(double lat, double lng) {
  return lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180;
}

Uri buildSafeGoogleMapsUri(double lat, double lng) {
  final safeLat = lat.isFinite ? lat.toStringAsFixed(6) : '0.0';
  final safeLng = lng.isFinite ? lng.toStringAsFixed(6) : '0.0';
  return Uri.https('www.google.com', '/maps', {'q': '$safeLat,$safeLng'});
}

({double lat, double lng})? parseCoordinatesOrMapUrl(String? rawInput) {
  final raw = (rawInput ?? '').trim();
  if (raw.isEmpty) return null;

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

  final uri = Uri.tryParse(raw);
  if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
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
    final mlat = double.tryParse(uri.queryParameters['mlat'] ?? '');
    final mlon = double.tryParse(uri.queryParameters['mlon'] ?? '');
    if (mlat != null && mlon != null && isValidLatLng(mlat, mlon)) {
      return (
        lat: double.parse(mlat.toStringAsFixed(6)),
        lng: double.parse(mlon.toStringAsFixed(6)),
      );
    }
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

Future<DeviceLocationFix?> detectDeviceLocation({Dio? dio}) async {
  final nativeFix = await platform_loc.detectNativePlatformLocation();
  if (nativeFix != null && isValidLatLng(nativeFix.lat, nativeFix.lng)) {
    return DeviceLocationFix(
      lat: double.parse(nativeFix.lat.toStringAsFixed(6)),
      lng: double.parse(nativeFix.lng.toStringAsFixed(6)),
      accuracyMeters: nativeFix.accuracyMeters,
      source: nativeFix.source,
    );
  }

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
