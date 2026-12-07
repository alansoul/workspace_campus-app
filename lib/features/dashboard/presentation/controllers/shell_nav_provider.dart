import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Top-level workspace destinations across Android and Windows Desktop.
enum OrbitRootDestination {
  overview,
  academics,
  freelance,
  messages,
  copilot,
  profile,
  admin,
}

final orbitRootDestinationProvider =
    StateProvider<OrbitRootDestination>((ref) => OrbitRootDestination.overview);

/// Active Academics section index synced between desktop rail, overview cards, and mobile tabs.
/// Indices match CampusAcademicsScreen sections:
/// 0: Timetable, 1: Attendance, 2: Notices, 3: Tasks, 4: Assignments,
/// 5: Exams & Labs, 6: Drive & Notes, 7: Events, 8: Campus Desk,
/// 9: Academics Overview, 10: Calendar, 11: Subjects, 12: Student Card, 13: Gmail Sync
final orbitAcademicsSectionProvider = StateProvider<int>((ref) => 9);

/// Active Freelance section index synced between desktop rail, role mode, and mobile switcher.
/// Indices match CampusFreelanceScreen sections:
/// 0: Campus Gigs, 1: Escrow Contracts, 2: Marketplace Jobs, 3: Finance & Wallet,
/// 4: Client Studio, 5: Talent Directory, 6: Agency Studio, 7: Insights & Profile,
/// 8: Marketplace Admin, 9: Services, Orders & AI
final orbitFreelanceSectionProvider = StateProvider<int>((ref) => 2);

final orbitDesktopSidebarExpandedProvider = StateProvider<bool>((ref) => true);

/// Legacy index provider kept synchronized for callers/tests inspecting primary tab state.
final bottomNavIndexProvider = StateProvider<int>((ref) => 0);
