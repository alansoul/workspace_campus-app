// ============================================================================
// segmented_pill_switch.dart
// Purpose: Generic two-option segmented pill toggle (`SegmentedPillSwitch<T>`)
//          with a smooth sliding highlight thumb and optional leading icons.
// Role in app: Used in authentication forms to switch cleanly between two
//              modes (such as Sign In vs. Sign Up) with animated feedback.
// ============================================================================

import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

/// Smooth two-option pill switcher with sliding thumb highlight.
class SegmentedPillSwitch<T> extends StatelessWidget {
  /// Currently selected option value.
  final T value;

  /// Value emitted when the left segment is tapped.
  final T leftValue;

  /// Value emitted when the right segment is tapped.
  final T rightValue;

  /// Display text for the left segment.
  final String leftLabel;

  /// Display text for the right segment.
  final String rightLabel;

  /// Optional leading icon shown on the left segment.
  final IconData? leftIcon;

  /// Optional leading icon shown on the right segment.
  final IconData? rightIcon;

  /// Callback invoked with `leftValue` or `rightValue` when tapped.
  final ValueChanged<T> onChanged;

  /// Total outer height of the pill track.
  final double height;

  /// Accent color applied to the active label, icon, and thumb shadow.
  final Color activeColor;

  /// Creates a `SegmentedPillSwitch`.
  const SegmentedPillSwitch({
    super.key,
    required this.value,
    required this.leftValue,
    required this.rightValue,
    required this.leftLabel,
    required this.rightLabel,
    required this.onChanged,
    this.leftIcon,
    this.rightIcon,
    this.height = 46,
    this.activeColor = AppColors.primary,
  });

  /// Builds the track, sliding thumb, and two interactive segment halves.
  @override
  Widget build(BuildContext context) {
    final isLeft = value == leftValue;

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE0E7FF)),
      ),
      // Measure available inner width so the thumb always spans exactly half.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final pillWidth = constraints.maxWidth / 2;
          return Stack(
            children: [
              // Sliding white thumb positioned under the active segment label.
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: isLeft ? 0 : pillWidth,
                top: 0,
                bottom: 0,
                width: pillWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withValues(alpha: 0.14),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              // Equal-width interactive segment labels layered above the thumb.
              Row(
                children: [
                  Expanded(
                    child: _SegmentButton(
                      label: leftLabel,
                      icon: leftIcon,
                      isActive: isLeft,
                      activeColor: activeColor,
                      onTap: () => onChanged(leftValue),
                    ),
                  ),
                  Expanded(
                    child: _SegmentButton(
                      label: rightLabel,
                      icon: rightIcon,
                      isActive: !isLeft,
                      activeColor: activeColor,
                      onTap: () => onChanged(rightValue),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Individual segment button inside `SegmentedPillSwitch`.
class _SegmentButton extends StatelessWidget {
  /// Text displayed inside this segment.
  final String label;

  /// Optional icon placed before `label`.
  final IconData? icon;

  /// Whether this segment currently matches the selected value.
  final bool isActive;

  /// Highlight color used when `isActive` is true.
  final Color activeColor;

  /// Callback triggered when the user taps anywhere in this half.
  final VoidCallback onTap;

  /// Creates a `_SegmentButton`.
  const _SegmentButton({
    required this.label,
    this.icon,
    required this.isActive,
    required this.activeColor,
    required this.onTap,
  });

  /// Builds the full-width tap target with animated active typography.
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // Make the entire segment area tappable, including transparent padding.
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 15,
                color: isActive ? activeColor : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              // Smoothly animate text weight and color when selection toggles.
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? activeColor : AppColors.textSecondary,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
