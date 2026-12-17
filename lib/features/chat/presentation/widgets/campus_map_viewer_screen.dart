// ============================================================================
// campus_map_viewer_screen.dart
// Purpose: Full-screen location viewer for shared chat coordinates, showing an
//          interactive OpenStreetMap WebView on mobile or a static Slippy tile
//          preview with external Google Maps launch on desktop/web.
// Role in app: Pushed via `openCampusMapViewer` from chat location messages;
//              uses `buildSafeGoogleMapsUri` from `device_location_helper.dart`.
// ============================================================================

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/device_location_helper.dart';

/// Pushes `CampusMapViewerScreen` onto the navigation stack to display `lat`/`lng`.
Future<void> openCampusMapViewer(
  BuildContext context, {
  required double lat,
  required double lng,
  String label = 'Shared Location',
  String address = '',
}) async {
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => CampusMapViewerScreen(
        lat: lat,
        lng: lng,
        label: label,
        address: address,
      ),
    ),
  );
}

/// Full-screen map viewer displaying a shared location pin, optional address banner,
/// clipboard copy action, and external Google Maps handoff.
class CampusMapViewerScreen extends StatefulWidget {
  /// Latitude of the shared campus pin in decimal degrees.
  final double lat;

  /// Longitude of the shared campus pin in decimal degrees.
  final double lng;

  /// Display title shown in the app bar and static preview card.
  final String label;

  /// Optional human-readable street or building address rendered under the app bar.
  final String address;

  /// Creates a `CampusMapViewerScreen` centered on `lat` and `lng`.
  const CampusMapViewerScreen({
    super.key,
    required this.lat,
    required this.lng,
    this.label = 'Shared Location',
    this.address = '',
  });

  /// Creates the mutable state managing the embedded WebView controller and loading state.
  @override
  State<CampusMapViewerScreen> createState() => _CampusMapViewerScreenState();
}

/// State handling platform WebView initialization and external Maps launch fallbacks.
class _CampusMapViewerScreenState extends State<CampusMapViewerScreen> {
  /// Embedded OpenStreetMap `WebViewController` initialized on Android/iOS only.
  WebViewController? _controller;

  /// Whether the embedded OpenStreetMap iframe is still finishing its initial load.
  bool _loading = false;

  /// True only on native Android and iOS where `webview_flutter` is supported.
  bool get _supportsEmbeddedWebView =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Initializes the embedded OpenStreetMap WebView on mobile platforms.
  @override
  void initState() {
    super.initState();
    // Skip WebView initialization on web/desktop so those targets render the static preview cleanly.
    if (_supportsEmbeddedWebView) {
      _loading = true;
      final lat = widget.lat.toStringAsFixed(6);
      final lng = widget.lng.toStringAsFixed(6);
      // Expand a +/- 0.012 degree bounding box around the pin for OpenStreetMap embed framing.
      final delta = 0.012;
      final bbox =
          '${(widget.lng - delta).toStringAsFixed(6)}%2C${(widget.lat - delta).toStringAsFixed(6)}%2C${(widget.lng + delta).toStringAsFixed(6)}%2C${(widget.lat + delta).toStringAsFixed(6)}';
      final html = '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=3.0">
  <style>
    html, body, iframe { margin:0; padding:0; width:100%; height:100%; border:0; background:#f1f5f9; }
  </style>
</head>
<body>
  <iframe
    src="https://www.openstreetmap.org/export/embed.html?bbox=$bbox&layer=mapnik&marker=$lat%2C$lng"
    allowfullscreen>
  </iframe>
</body>
</html>
''';
      // Initialize WebViewController and fall back to static preview if platform setup throws.
      try {
        final ctrl = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageFinished: (_) {
                if (mounted) setState(() => _loading = false);
              },
              onWebResourceError: (_) {
                if (mounted) setState(() => _loading = false);
              },
            ),
          );
        ctrl.loadHtmlString(html);
        _controller = ctrl;
      } catch (_) {
        _controller = null;
        _loading = false;
      }
    }
  }

  /// Opens the pin in external Google Maps, or copies the Maps URL to clipboard on failure.
  Future<void> _launchExternalMaps() async {
    final googleUri = buildSafeGoogleMapsUri(widget.lat, widget.lng);
    try {
      final launched = await launchUrl(
        googleUri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return;
    } catch (_) {}

    // Fallback when no external browser/maps handler succeeds: copy the URL and notify the user.
    if (!mounted) return;
    final coords = '${widget.lat.toStringAsFixed(6)}, ${widget.lng.toStringAsFixed(6)}';
    await Clipboard.setData(ClipboardData(text: googleUri.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied Maps link ($coords) to clipboard.')),
    );
  }

  /// Builds the app bar, optional address header, and platform-adaptive map viewport.
  @override
  Widget build(BuildContext context) {
    final coords =
        '${widget.lat.toStringAsFixed(6)}, ${widget.lng.toStringAsFixed(6)}';
    final osmTileUrl = _buildOsmStaticPreviewUrl(widget.lat, widget.lng);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to chat',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            Text(
              coords,
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Copy coordinates',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: coords));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Copied $coords')),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF008069),
              ),
              onPressed: _launchExternalMaps,
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Google Maps'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Optional address strip rendered only when a non-empty address was attached.
          if (widget.address.trim().isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: AppColors.card(context),
              child: Row(
                children: [
                  const Icon(
                    Icons.place_rounded,
                    size: 18,
                    color: Color(0xFF059669),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.address,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          // Render interactive WebView on mobile when ready; otherwise show centered static tile card.
          Expanded(
            child: _supportsEmbeddedWebView && _controller != null
                ? Stack(
                    children: [
                      WebViewWidget(controller: _controller!),
                      if (_loading)
                        const Center(child: CircularProgressIndicator()),
                    ],
                  )
                : Center(
                    // Constrain desktop/web fallback card width to 560px for balanced presentation.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // Static OSM Slippy tile preview with offline/network icon fallback.
                                  Image.network(
                                    osmTileUrl,
                                    width: 480,
                                    height: 280,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 480,
                                      height: 260,
                                      color: AppColors.pastelMint(context),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.map_rounded,
                                        size: 64,
                                        color: Color(0xFF059669),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF059669),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.3),
                                          blurRadius: 10,
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.location_on_rounded,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              widget.label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Coordinates: $coords',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12.5,
                                color: AppColors.textMuted(context),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              alignment: WrapAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => Navigator.of(context).maybePop(),
                                  icon: const Icon(Icons.arrow_back_rounded, size: 17),
                                  label: const Text('Back to Chat'),
                                ),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF008069),
                                  ),
                                  onPressed: _launchExternalMaps,
                                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                                  label: const Text('Open in Google Maps'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Computes the OpenStreetMap Slippy tile URL containing `lat` and `lng` at zoom 14.
String _buildOsmStaticPreviewUrl(double lat, double lng) {
  // Single OSM Slippy tile at zoom 14 around the shared pin
  const zoom = 14;
  // Convert geographic degrees into Web Mercator tile indices (x, y) clamped to grid bounds.
  final n = 1 << zoom;
  final x = ((lng + 180.0) / 360.0 * n).floor().clamp(0, n - 1);
  final latRad = lat * 3.141592653589793 / 180.0;
  final mercN = _ln((_tan(latRad) + 1.0 / _cos(latRad)).abs().clamp(1e-9, 1e9));
  final y = ((1.0 - mercN / 3.141592653589793) / 2.0 * n).floor().clamp(0, n - 1);
  return 'https://tile.openstreetmap.org/$zoom/$x/$y.png';
}

/// Lightweight tangent helper derived from `_sin` and `_cos` for Mercator projection.
double _tan(double x) => _sin(x) / _cos(x);

/// Pure-Dart sine approximation used to project latitude without importing `dart:math`.
double _sin(double x) {
  // Fast Taylor series over [-pi, pi]
  var v = x % (2 * 3.141592653589793);
  if (v > 3.141592653589793) v -= 2 * 3.141592653589793;
  final v2 = v * v;
  return v * (1 - v2 / 6 * (1 - v2 / 20 * (1 - v2 / 42)));
}

/// Pure-Dart cosine Taylor approximation over `[-pi, pi]` for Mercator projection.
double _cos(double x) {
  var v = x % (2 * 3.141592653589793);
  if (v > 3.141592653589793) v -= 2 * 3.141592653589793;
  final v2 = v * v;
  return 1 - v2 / 2 * (1 - v2 / 12 * (1 - v2 / 30 * (1 - v2 / 56)));
}

/// Pure-Dart natural logarithm approximation used in Web Mercator tile Y projection.
double _ln(double x) {
  // Natural log using artanh series on scaled mantissa
  var val = x;
  var exp = 0;
  while (val >= 2.0) {
    val /= 2.0;
    exp++;
  }
  while (val < 1.0) {
    val *= 2.0;
    exp--;
  }
  final y = (val - 1) / (val + 1);
  final y2 = y * y;
  var term = y;
  var sum = 0.0;
  for (var k = 1; k <= 9; k += 2) {
    sum += term / k;
    term *= y2;
  }
  return 2 * sum + exp * 0.6931471805599453;
}

// Keep jsonEncode referenced so conditional imports or debug metadata helpers work cleanly if needed.

/// Serializes map pin coordinates (`lat`, `lng`) and `label` as a JSON string.
String encodeMapPointMeta(double lat, double lng, String label) =>
    jsonEncode({'lat': lat, 'lng': lng, 'label': label});
