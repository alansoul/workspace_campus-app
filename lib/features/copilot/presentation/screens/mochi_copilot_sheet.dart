import 'package:flutter/material.dart';

import 'atlas_copilot_screen.dart';

class MochiCopilotSheet extends StatelessWidget {
  const MochiCopilotSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SizedBox(
        height: screenH * 0.94,
        child: const AtlasCopilotScreen(isModal: true),
      ),
    );
  }
}
