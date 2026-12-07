import 'package:flutter/material.dart';

class ScrollIslandAction {
  const ScrollIslandAction({
    required this.label,
    required this.onTap,
    this.icon,
    this.active = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool active;
}

/// Apple Dynamic Island / macOS-inspired scroll-reactive floating notch bar.
/// Animates smoothly down from top-center once the user scrolls past [threshold].
class DynamicScrollIslandBar extends StatefulWidget {
  const DynamicScrollIslandBar({
    super.key,
    required this.visible,
    required this.title,
    required this.accentColor,
    this.subtitle,
    this.metric,
    this.actions = const [],
    this.onScrollToTop,
  });

  final bool visible;
  final String title;
  final String? subtitle;
  final String? metric;
  final Color accentColor;
  final List<ScrollIslandAction> actions;
  final VoidCallback? onScrollToTop;

  @override
  State<DynamicScrollIslandBar> createState() => _DynamicScrollIslandBarState();
}

class _DynamicScrollIslandBarState extends State<DynamicScrollIslandBar> {
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant DynamicScrollIslandBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible && _expanded) {
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dur = reduceMotion ? Duration.zero : const Duration(milliseconds: 280);

    return IgnorePointer(
      ignoring: !widget.visible,
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 10, left: 16, right: 16),
          child: AnimatedSlide(
            duration: dur,
            curve: Curves.easeOutCubic,
            offset: widget.visible ? Offset.zero : const Offset(0, -1.2),
            child: AnimatedOpacity(
              duration: dur,
              curve: Curves.easeOutCubic,
              opacity: widget.visible ? 1 : 0,
              child: AnimatedContainer(
                duration: dur,
                curve: Curves.easeOutCubic,
                constraints: const BoxConstraints(maxWidth: 460),
                padding: EdgeInsets.symmetric(
                  horizontal: _expanded ? 14 : 12,
                  vertical: _expanded ? 10 : 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xEB0B1222),
                  borderRadius: BorderRadius.circular(_expanded ? 22 : 999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.36),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => setState(() => _expanded = !_expanded),
                          borderRadius: BorderRadius.circular(999),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: widget.accentColor,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: widget.accentColor
                                          .withValues(alpha: 0.8),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 165),
                                child: Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.1,
                                  ),
                                ),
                              ),
                              if (widget.subtitle != null &&
                                  widget.subtitle!.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 90),
                                  child: Text(
                                    '· ${widget.subtitle}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.7),
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (widget.metric != null &&
                            widget.metric!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: widget.accentColor.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: widget.accentColor.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              widget.metric!,
                              style: TextStyle(
                                color: widget.accentColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                        if (widget.actions.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () => setState(() => _expanded = !_expanded),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _expanded
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                        if (widget.onScrollToTop != null) ...[
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: widget.onScrollToTop,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.arrow_upward_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_expanded && widget.actions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Divider(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: widget.actions.map((act) {
                          return InkWell(
                            onTap: () {
                              setState(() => _expanded = false);
                              act.onTap();
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: act.active
                                    ? widget.accentColor
                                    : Colors.white.withValues(alpha: 0.11),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (act.icon != null) ...[
                                    Icon(
                                      act.icon,
                                      size: 13,
                                      color: act.active
                                          ? const Color(0xFF06111E)
                                          : Colors.white,
                                    ),
                                    const SizedBox(width: 5),
                                  ],
                                  Text(
                                    act.label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: act.active
                                          ? const Color(0xFF06111E)
                                          : Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
