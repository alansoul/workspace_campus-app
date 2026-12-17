// ============================================================================
// module_screens.dart
// Purpose: Lightweight route wrapper widgets for the primary Campus modules
//          (Academics, Channels/Chat, and Freelance).
// Role in app: Used by `DashboardShell` when pushing dedicated full-screen
//              feature routes so dashboard navigation stays decoupled from
//              individual feature screen constructors.
// ============================================================================

import 'package:flutter/material.dart';
import '../../../academics/presentation/screens/campus_academics_screen.dart';
import '../../../chat/presentation/screens/campus_chat_screen.dart';
import '../../../freelance/presentation/screens/campus_freelance_screen.dart';

/// Route wrapper screen that opens `CampusAcademicsScreen` at `initialTab`.
class DedicatedAcademicsScreen extends StatelessWidget {
  /// Creates a `DedicatedAcademicsScreen`, defaulting to tab index `0`.
  const DedicatedAcademicsScreen({super.key, this.initialTab = 0});

  /// Zero-based tab index selected when `CampusAcademicsScreen` opens.
  final int initialTab;

  /// Builds `CampusAcademicsScreen` configured with `initialTab`.
  @override
  Widget build(BuildContext context) {
    return CampusAcademicsScreen(initialTab: initialTab);
  }
}

/// Route wrapper screen that displays `CampusChatScreen` for channels and calls.
class DedicatedChannelsScreen extends StatelessWidget {
  /// Creates a `DedicatedChannelsScreen`.
  const DedicatedChannelsScreen({super.key});

  /// Builds the full-screen `CampusChatScreen`.
  @override
  Widget build(BuildContext context) {
    return const CampusChatScreen();
  }
}

/// Route wrapper screen that displays `CampusFreelanceScreen` for gigs and escrow.
class DedicatedFreelanceScreen extends StatelessWidget {
  /// Creates a `DedicatedFreelanceScreen`.
  const DedicatedFreelanceScreen({super.key});

  /// Builds the full-screen `CampusFreelanceScreen`.
  @override
  Widget build(BuildContext context) {
    return const CampusFreelanceScreen();
  }
}