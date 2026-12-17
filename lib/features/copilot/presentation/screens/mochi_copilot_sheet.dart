// ============================================================================
// mochi_copilot_sheet.dart
// Purpose: Bottom-sheet wrapper that presents the Atlas/Mochi Copilot screen as
//          a tall rounded modal overlay.
// Role in app: Opened from floating copilot triggers across the mobile and
//              desktop navigation shell; delegates all UI and state to
//              `AtlasCopilotScreen` with `isModal: true`.
// ============================================================================

import 'package:flutter/material.dart';

import 'atlas_copilot_screen.dart';

/// Modal bottom sheet container that hosts `AtlasCopilotScreen` at 94% height.
class MochiCopilotSheet extends StatelessWidget {
  /// Creates a `MochiCopilotSheet`.
  const MochiCopilotSheet({super.key});

  /// Builds a top-rounded sheet occupying 94% of the current viewport height.
  @override
  Widget build(BuildContext context) {
    // Size the sheet dynamically from the current window height so it works
    // cleanly across phones, tablets, and desktop windows.
    final screenH = MediaQuery.sizeOf(context).height;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SizedBox(
        height: screenH * 0.94,
        // Passing `isModal: true` displays the close button in the Copilot AppBar.
        child: const AtlasCopilotScreen(isModal: true),
      ),
    );
  }
}
