import 'dart:ui';
import 'package:flutter/material.dart';

class EdgeSwitcherOverlay extends StatefulWidget {
  final Widget child;
  final Function(int) onSelectApp;
  final VoidCallback onOpenAi;
  final bool enabled;

  const EdgeSwitcherOverlay({
    super.key,
    required this.child,
    required this.onSelectApp,
    required this.onOpenAi,
    this.enabled = true,
  });

  @override
  State<EdgeSwitcherOverlay> createState() => _EdgeSwitcherOverlayState();
}

class _EdgeSwitcherOverlayState extends State<EdgeSwitcherOverlay> {
  bool _isOpen = false;

  void _toggle() => setState(() => _isOpen = !_isOpen);

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        widget.child,

        // Tap-outside barrier when edge panel is expanded
        if (_isOpen)
          Positioned.fill(
            child: GestureDetector(
              onTap: _toggle,
              behavior: HitTestBehavior.translucent,
              child: Container(color: Colors.black.withValues(alpha: 0.15)),
            ),
          ),

        // Slide-out Dock + Handle (GPU composited slide, zero layout thrash)
        Positioned(
          right: 0,
          top: MediaQuery.sizeOf(context).height * 0.56,
          child: RepaintBoundary(
            child: AnimatedSlide(
              duration: (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              offset: _isOpen ? Offset.zero : const Offset(76 / 90, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Edge Trigger Pill (Subtle translucent glass handle on bezel)
                  GestureDetector(
                    onTap: _toggle,
                    onHorizontalDragUpdate: (details) {
                      if (details.primaryDelta! < -4 && !_isOpen) _toggle();
                      if (details.primaryDelta! > 4 && _isOpen) _toggle();
                    },
                    child: Container(
                      width: 14,
                      height: 52,
                      decoration: BoxDecoration(
                        color: (isDark
                                ? const Color(0xFF1E293B)
                                : const Color(0xFFE2E8F0))
                            .withValues(alpha: 0.86),
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(10),
                        ),
                        border: Border.all(
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.08),
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.chevron_left_rounded,
                          color: isDark ? Colors.white70 : const Color(0xFF475569),
                          size: 14,
                        ),
                      ),
                    ),
                  ),

                  // Frosted-Glass Floating Quick-Switcher Dock
                  ClipRRect(
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(24),
                    ),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        width: 76,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _dockIconButton(
                              icon: Icons.school_rounded,
                              color: const Color(0xFF2563EB),
                              tooltip: 'Academics',
                              onTap: () {
                                _toggle();
                                widget.onSelectApp(0);
                              },
                            ),
                            const SizedBox(height: 14),
                            _dockIconButton(
                              icon: Icons.forum_rounded,
                              color: const Color(0xFF7C3AED),
                              tooltip: 'Channels',
                              onTap: () {
                                _toggle();
                                widget.onSelectApp(1);
                              },
                            ),
                            const SizedBox(height: 14),
                            _dockIconButton(
                              icon: Icons.work_rounded,
                              color: const Color(0xFFD97706),
                              tooltip: 'Freelance',
                              onTap: () {
                                _toggle();
                                widget.onSelectApp(2);
                              },
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Divider(height: 1),
                            ),
                            _dockIconButton(
                              icon: Icons.auto_awesome,
                              color: const Color(0xFF0B57D0),
                              tooltip: 'Campus AI',
                              onTap: () {
                                _toggle();
                                widget.onOpenAi();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _dockIconButton({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return IconButton(
      icon: Icon(icon, color: color, size: 24),
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: color.withValues(alpha: 0.12),
        padding: const EdgeInsets.all(12),
      ),
    );
  }
}