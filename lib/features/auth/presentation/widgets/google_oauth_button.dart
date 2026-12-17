// ============================================================================
// google_oauth_button.dart
// Purpose: Pill-shaped Google OAuth button with a custom-painted Google "G"
//          logo and an inline cancelable loading state for browser sign-in.
// Role in app: Used on authentication screens to trigger Google OAuth login
//              or let the user abort a pending browser handoff.
// ============================================================================

import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

/// Minimal pill-shaped Google OAuth CTA button with instant inline cancel option.
class GoogleOAuthButton extends StatelessWidget {
  /// Callback triggered when the user taps the button in its idle state.
  final VoidCallback? onPressed;

  /// Optional callback invoked when the user taps the button during `isLoading`.
  final VoidCallback? onCancel;

  /// Whether an external browser OAuth flow is currently in progress.
  final bool isLoading;

  /// Button caption displayed beside the Google emblem when idle.
  final String label;

  /// Creates a `GoogleOAuthButton`.
  const GoogleOAuthButton({
    super.key,
    required this.onPressed,
    this.onCancel,
    this.isLoading = false,
    this.label = 'Continue with Google',
  });

  /// Builds either the cancelable browser-wait button or the standard Google CTA.
  @override
  Widget build(BuildContext context) {
    // Loading state: shows spinner and lets user tap to cancel the OAuth flow.
    if (isLoading) {
      return OutlinedButton(
        onPressed: onCancel,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
          padding: const EdgeInsets.symmetric(vertical: 13.5, horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 17,
              width: 17,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                'Waiting for browser • Cancel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Idle/disabled state: fade smoothly when `onPressed` is null.
    final enabled = onPressed != null;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: enabled ? 1.0 : 0.6,
      child: OutlinedButton(
        onPressed: enabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
          padding: const EdgeInsets.symmetric(vertical: 13.5, horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Vector-painted Google logo avoids bundling external raster icons.
            const SizedBox(
              width: 18,
              height: 18,
              child: CustomPaint(painter: _GoogleLogoPainter()),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom painter that draws the four-color Google "G" mark using canvas arcs.
class _GoogleLogoPainter extends CustomPainter {
  /// Creates a constant `_GoogleLogoPainter`.
  const _GoogleLogoPainter();

  /// Paints the red, yellow, green, and blue segments plus horizontal crossbar.
  @override
  void paint(Canvas canvas, Size size) {
    // Derive circle geometry and stroke thickness proportionally from `size`.
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.44;
    final stroke = size.width * 0.20;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top arc
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.85, false, paint);

    // Yellow left arc
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.5, 1.25, false, paint);

    // Green bottom arc
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.55, 1.95, false, paint);

    // Blue right arc + horizontal crossbar with square cap to meet the ring.
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.1, 0.72, false, paint);
    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(center.dx + radius + stroke * 0.42, center.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.square,
    );
  }

  /// Logo geometry is static, so repaints are never needed.
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
