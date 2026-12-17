// ============================================================================
// fluid_auth_backdrop.dart
// Purpose: Animated pastel aurora backdrop (`FluidAuthBackdrop`) and blurred
//          glass container (`FrostedGlassCard`) used around authentication views.
// Role in app: Wraps `LoginScreen` to handle safe-area spacing, responsive
//              centering up to `maxWidth`, and optional bottom-pinned footers.
// ============================================================================

import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

/// Soft pastel aurora backdrop + frosted glass container inspired by modern fluid mobile UIs.
class FluidAuthBackdrop extends StatefulWidget {
  final Widget child;
  final Widget? bottomFooter;
  final double maxWidth;

  /// Creates a `FluidAuthBackdrop` constraining centered content to `maxWidth`.
  const FluidAuthBackdrop({
    super.key,
    required this.child,
    this.bottomFooter,
    this.maxWidth = 440,
  });

  /// Creates the state managing the subtle ambient orb entrance animation.
  @override
  State<FluidAuthBackdrop> createState() => _FluidAuthBackdropState();
}

/// Drives the one-shot ambient orb settle animation while respecting accessibility settings.
class _FluidAuthBackdropState extends State<FluidAuthBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ambientController;

  /// Initializes the 900ms animation controller for background orb drift.
  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  /// Respects OS "Reduce Motion" settings (`disableAnimations`) or plays the entrance drift.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (disableAnimations) {
      // Jump straight to the final orb positions when animations are disabled.
      _ambientController.value = 1.0;
    } else if (_ambientController.status == AnimationStatus.dismissed) {
      _ambientController.forward();
    }
  }

  /// Disposes the ambient animation controller.
  @override
  void dispose() {
    _ambientController.dispose();
    super.dispose();
  }

  /// Builds the layered gradient + floating glow orbs + responsive scrollable foreground.
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Base soft pastel vertical gradient
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.auroraLavender,
                Color(0xFFF8FAFF),
                AppColors.auroraSky,
              ],
            ),
          ),
        ),
        // Floating ambient pastel orbs (gentle drift isolated from foreground content)
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _ambientController,
              builder: (context, _) {
                final t = _ambientController.value;
                return Stack(
                  children: [
                    Positioned(
                      top: -90 + (t * 28),
                      left: -70 + (t * 20),
                      child: const _GlowOrb(
                        size: 290,
                        color: AppColors.auroraPink,
                        opacity: 0.85,
                      ),
                    ),
                    Positioned(
                      top: 120 - (t * 24),
                      right: -85 + (t * 16),
                      child: _GlowOrb(
                        size: 260,
                        color: const Color(0xFFC7D2FE).withValues(alpha: 0.6),
                        opacity: 0.9,
                      ),
                    ),
                    Positioned(
                      bottom: -100 + (t * 22),
                      left: 30 - (t * 18),
                      child: _GlowOrb(
                        size: 310,
                        color: const Color(0xFFBAE6FD).withValues(alpha: 0.65),
                        opacity: 0.9,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        // Foreground content: vertically centered on tall screens, scrollable on compact screens.
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: ConstrainedBox(
                  // Ensure minHeight fills the viewport so `Center` and `spaceBetween` work cleanly.
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 26).clamp(0.0, 4000.0),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: widget.maxWidth),
                      // Pin `bottomFooter` at the bottom on mobile; desktop passes null here.
                      child: widget.bottomFooter == null
                          ? widget.child
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              mainAxisSize: MainAxisSize.max,
                              children: [
                                const SizedBox(height: 6),
                                widget.child,
                                Padding(
                                  padding: const EdgeInsets.only(top: 18),
                                  child: widget.bottomFooter!,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Soft radial-gradient decorative orb rendered behind frosted auth cards.
class _GlowOrb extends StatelessWidget {
  final double size;
  final Color color;
  final double opacity;

  /// Creates a circular radial-gradient `_GlowOrb`.
  const _GlowOrb({
    required this.size,
    required this.color,
    required this.opacity,
  });

  /// Renders the radial gradient fading cleanly to transparent at the outer edge.
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0.0),
          ],
        ),
      ),
    );
  }
}

/// Reusable frosted glass card wrapper for auth and bottom onboarding cards.
class FrostedGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? tintColor;

  /// Creates a `FrostedGlassCard` with configurable padding, corner radius, and tint.
  const FrostedGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.borderRadius = 28,
    this.tintColor,
  });

  /// Builds a `RepaintBoundary`-isolated frosted glass surface using `BackdropFilter`.
  @override
  Widget build(BuildContext context) {
    // Isolate the backdrop blur in its own RepaintBoundary so child animations stay smooth.
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: tintColor ?? Colors.white.withValues(alpha: 0.93),
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: const Color(0xFFE2E8F0).withValues(alpha: 0.95),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4766BE).withValues(alpha: 0.12),
                  blurRadius: 36,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
