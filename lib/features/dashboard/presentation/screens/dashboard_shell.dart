import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/design_system/orbit_components.dart';
import 'package:campus_mobile/core/design_system/orbit_tokens.dart';
import 'package:campus_mobile/core/services/activity_tracker.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/academics/presentation/screens/campus_academics_screen.dart';
import 'package:campus_mobile/features/academics/presentation/widgets/academics_dialogs.dart';
import 'package:campus_mobile/features/admin/presentation/views/admin_console_view.dart';
import 'package:campus_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:campus_mobile/features/chat/presentation/screens/campus_chat_screen.dart';
import 'package:campus_mobile/features/chat/presentation/widgets/commerce_event_widgets.dart'
    show CircleAvatarWidget;
import 'package:campus_mobile/features/copilot/presentation/screens/atlas_copilot_screen.dart';
import 'package:campus_mobile/features/copilot/presentation/screens/mochi_copilot_sheet.dart';
import 'package:campus_mobile/features/freelance/data/services/freelance_service.dart';
import 'package:campus_mobile/features/freelance/presentation/screens/campus_freelance_screen.dart';
import 'package:campus_mobile/features/settings/presentation/screens/mochi_settings_screen.dart';
import 'package:campus_mobile/shared/widgets/northstar_logo.dart';
import 'package:campus_mobile/shared/widgets/obsidian_moon_toggle.dart';
import '../controllers/shell_nav_provider.dart';
import '../widgets/edge_switcher_overlay.dart';
import '../widgets/orbit_command_palette.dart';
import '../widgets/orbit_overview_workspace.dart';

export '../controllers/shell_nav_provider.dart' show bottomNavIndexProvider;

/// Unified Northstar Orbit Application Shell across Android and Windows Desktop.
/// Preserves all Auth, Academics, Freelance, Chat, AI Copilot, and Admin workflows
/// with zero web modifications.
class DashboardShell extends ConsumerWidget {
  const DashboardShell({super.key});

  void _navigateDestination(
    BuildContext context,
    WidgetRef ref,
    OrbitRootDestination dest, {
    int? academicsTab,
    int? freelanceTab,
    required bool isDesktop,
  }) {
    if (academicsTab != null) {
      ref.read(orbitAcademicsSectionProvider.notifier).state = academicsTab;
    }
    if (freelanceTab != null) {
      ref.read(orbitFreelanceSectionProvider.notifier).state = freelanceTab;
    }

    if (!isDesktop && dest == OrbitRootDestination.messages) {
      ref.read(workspaceActivityProvider.notifier).recordCategoryEvent('Communication');
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CampusChatScreen()),
      );
      return;
    }

    if (!isDesktop && dest == OrbitRootDestination.copilot) {
      _openAiSheet(context, ref);
      return;
    }

    final cat = switch (dest) {
      OrbitRootDestination.academics => 'Academics',
      OrbitRootDestination.freelance => 'Marketplace',
      OrbitRootDestination.messages => 'Communication',
      OrbitRootDestination.copilot => 'AI',
      _ => null,
    };
    if (cat != null) {
      ref.read(workspaceActivityProvider.notifier).recordCategoryEvent(cat);
    }

    ref.read(orbitRootDestinationProvider.notifier).state = dest;
    ref.read(bottomNavIndexProvider.notifier).state = switch (dest) {
      OrbitRootDestination.overview => 0,
      OrbitRootDestination.academics => 1,
      OrbitRootDestination.freelance => 2,
      OrbitRootDestination.profile => 3,
      OrbitRootDestination.admin => 4,
      _ => 0,
    };
  }

  void _openAiSheet(BuildContext context, WidgetRef ref) {
    ref.read(workspaceActivityProvider.notifier).recordCategoryEvent('AI');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const MochiCopilotSheet(),
    );
  }

  void _openQuickCreateSheet(BuildContext context, WidgetRef ref) {
    final academics = ref.read(academicsServiceProvider);
    showOrbitAdaptiveModal<void>(
      context: context,
      desktopMaxWidth: 440,
      builder: (ctx) {
        final t = ctx.orbit;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            OrbitSpacing.md,
            OrbitSpacing.sm,
            OrbitSpacing.md,
            OrbitSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Quick Create & Actions',
                style: OrbitTypography.sectionTitle(ctx),
              ),
              const SizedBox(height: 4),
              Text(
                'Add coursework, notices, or jump directly to collaborative tools.',
                style: OrbitTypography.secondary(ctx),
              ),
              const SizedBox(height: OrbitSpacing.md),
              _QuickActionTile(
                icon: Icons.task_alt_rounded,
                title: 'Add Personal Task',
                subtitle: 'Save to academic planner',
                iconColor: t.primary,
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateTaskDialog(context, academics);
                },
              ),
              _QuickActionTile(
                icon: Icons.assignment_outlined,
                title: 'New Coursework Assignment',
                subtitle: 'Track subject deadline and priority',
                iconColor: t.secondaryBlue,
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateAssignmentDialog(context, academics);
                },
              ),
              _QuickActionTile(
                icon: Icons.campaign_outlined,
                title: 'Post Campus Notice',
                subtitle: 'Broadcast bulletin to university feed',
                iconColor: t.warning,
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateNoticeDialog(context, academics);
                },
              ),
              _QuickActionTile(
                icon: Icons.celebration_outlined,
                title: 'Publish Campus Event',
                subtitle: 'Create an RSVP campus listing',
                iconColor: t.success,
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateEventDialog(context, academics);
                },
              ),
              _QuickActionTile(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'Open Messages & Calls',
                subtitle: 'Realtime channels, DMs and LiveKit voice',
                iconColor: t.secondaryBlue,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CampusChatScreen()),
                  );
                },
              ),
              _QuickActionTile(
                icon: Icons.auto_awesome_outlined,
                title: 'Ask Atlas AI Copilot',
                subtitle: 'Academic queries and drafting assistant',
                iconColor: t.primary,
                onTap: () {
                  Navigator.pop(ctx);
                  _openAiSheet(context, ref);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _switchWorkspaceMode(
    BuildContext context,
    WidgetRef ref,
    String mode,
  ) async {
    final fs = ref.read(freelanceServiceProvider);
    final err = await fs.switchWorkspaceMode(mode);
    try {
      await ref.read(authControllerProvider.notifier).switchWorkspaceMode(mode);
    } catch (_) {}
    if (!context.mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    if (mode == 'ADMIN') {
      ref.read(orbitRootDestinationProvider.notifier).state =
          OrbitRootDestination.admin;
      return;
    }
    final defaultTab = switch (mode) {
      'CLIENT' => 4,
      'AGENCY' => 6,
      _ => 2,
    };
    ref.read(orbitFreelanceSectionProvider.notifier).state = defaultTab;
    ref.read(orbitRootDestinationProvider.notifier).state =
        OrbitRootDestination.freelance;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dest = ref.watch(orbitRootDestinationProvider);
    final sidebarExpanded = ref.watch(orbitDesktopSidebarExpandedProvider);
    final academicsTab = ref.watch(orbitAcademicsSectionProvider);
    final freelanceTab = ref.watch(orbitFreelanceSectionProvider);
    final user = ref.watch(authControllerProvider).valueOrNull;
    final academics = ref.watch(academicsServiceProvider);
    final freelance = ref.watch(freelanceServiceProvider);

    final isAdmin = (user?.isAdminCapable == true) ||
        const ['ADMIN', 'SUPER_ADMIN', 'FINANCE_OPERATOR', 'SUPPORT_OPERATOR']
            .contains(user?.role ?? '');
    final t = context.orbit;
    final safeDest = (!isAdmin && dest == OrbitRootDestination.admin)
        ? OrbitRootDestination.overview
        : dest;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isDesktop = maxW >= OrbitBreakpoints.desktopMin;
        final Widget stageBody = _buildActiveStage(
          context: context,
          ref: ref,
          dest: safeDest,
          isDesktop: isDesktop,
          user: user,
          isAdmin: isAdmin,
        );

        if (isDesktop) {
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
              showOrbitCommandPalette(
                context: context,
                ref: ref,
                isAdmin: isAdmin,
                onOpenAi: () => _navigateDestination(
                  context,
                  ref,
                  OrbitRootDestination.copilot,
                  isDesktop: true,
                ),
              ),
          const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
              ref.read(orbitDesktopSidebarExpandedProvider.notifier).state =
                  !sidebarExpanded,
          const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
              _navigateDestination(
                context,
                ref,
                OrbitRootDestination.overview,
                isDesktop: true,
              ),
          const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
              _navigateDestination(
                context,
                ref,
                OrbitRootDestination.academics,
                isDesktop: true,
              ),
          const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
              _navigateDestination(
                context,
                ref,
                OrbitRootDestination.freelance,
                isDesktop: true,
              ),
          const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
              _navigateDestination(
                context,
                ref,
                OrbitRootDestination.messages,
                isDesktop: true,
              ),
          const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
              _navigateDestination(
                context,
                ref,
                OrbitRootDestination.copilot,
                isDesktop: true,
              ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: t.background,
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DesktopPrimaryRail(
                  activeDest: safeDest,
                  isAdmin: isAdmin,
                  user: user,
                  onSelect: (next) => _navigateDestination(
                    context,
                    ref,
                    next,
                    isDesktop: true,
                  ),
                  onOpenSettings: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MochiSettingsScreen(),
                      ),
                    );
                  },
                ),
                if (sidebarExpanded &&
                    safeDest != OrbitRootDestination.messages &&
                    safeDest != OrbitRootDestination.copilot)
                  _DesktopSecondarySidebar(
                    dest: safeDest,
                    academics: academics,
                    freelance: freelance,
                    academicsTab: academicsTab,
                    freelanceTab: freelanceTab,
                    isAdmin: isAdmin,
                    onSelectAcademicsTab: (tab) => _navigateDestination(
                      context,
                      ref,
                      OrbitRootDestination.academics,
                      academicsTab: tab,
                      isDesktop: true,
                    ),
                    onSelectFreelanceTab: (tab) => _navigateDestination(
                      context,
                      ref,
                      OrbitRootDestination.freelance,
                      freelanceTab: tab,
                      isDesktop: true,
                    ),
                    onSwitchMode: (mode) =>
                        _switchWorkspaceMode(context, ref, mode),
                    onOpenDestination: (d) =>
                        _navigateDestination(context, ref, d, isDesktop: true),
                    onOpenQuickCreate: () => _openQuickCreateSheet(context, ref),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (safeDest != OrbitRootDestination.messages)
                        _DesktopTopToolbar(
                          dest: safeDest,
                          academics: academics,
                          freelance: freelance,
                          academicsTab: academicsTab,
                          freelanceTab: freelanceTab,
                          sidebarExpanded: sidebarExpanded,
                          isAdmin: isAdmin,
                          onToggleSidebar: () => ref
                              .read(orbitDesktopSidebarExpandedProvider.notifier)
                              .state = !sidebarExpanded,
                          onOpenCommandPalette: () => showOrbitCommandPalette(
                            context: context,
                            ref: ref,
                            isAdmin: isAdmin,
                            onOpenAi: () => _navigateDestination(
                              context,
                              ref,
                              OrbitRootDestination.copilot,
                              isDesktop: true,
                            ),
                          ),
                          onSwitchMode: (m) =>
                              _switchWorkspaceMode(context, ref, m),
                          onOpenNotifications: () => _navigateDestination(
                            context,
                            ref,
                            OrbitRootDestination.academics,
                            academicsTab: 2,
                            isDesktop: true,
                          ),
                          onOpenQuickCreate: () =>
                              _openQuickCreateSheet(context, ref),
                          onOpenProfile: () => _navigateDestination(
                            context,
                            ref,
                            OrbitRootDestination.profile,
                            isDesktop: true,
                          ),
                          user: user,
                        ),
                      Expanded(child: stageBody),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Android / Mobile Native Shell (< 900px)
    final mobileNavIdx = switch (safeDest) {
      OrbitRootDestination.overview => 0,
      OrbitRootDestination.academics => 1,
      OrbitRootDestination.freelance => 2,
      OrbitRootDestination.profile => 4,
      OrbitRootDestination.admin => 4,
      _ => 0,
    };

    final mobileTitle = switch (safeDest) {
      OrbitRootDestination.overview => 'Northstar',
      OrbitRootDestination.academics => 'Academics',
      OrbitRootDestination.freelance => 'Freelance',
      OrbitRootDestination.profile => 'Account',
      OrbitRootDestination.admin => 'Admin',
      OrbitRootDestination.messages => 'Messages',
      OrbitRootDestination.copilot => 'Atlas AI',
    };

    return PopScope(
      canPop: safeDest == OrbitRootDestination.overview,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && safeDest != OrbitRootDestination.overview) {
          ref.read(orbitRootDestinationProvider.notifier).state =
              OrbitRootDestination.overview;
        }
      },
      child: EdgeSwitcherOverlay(
        enabled: true,
        onSelectApp: (idx) {
          if (idx == 0) {
            _navigateDestination(
              context,
              ref,
              OrbitRootDestination.academics,
              isDesktop: false,
            );
          } else if (idx == 1) {
            _navigateDestination(
              context,
              ref,
              OrbitRootDestination.messages,
              isDesktop: false,
            );
          } else {
            _navigateDestination(
              context,
              ref,
              OrbitRootDestination.freelance,
              isDesktop: false,
            );
          }
        },
        onOpenAi: () => _openAiSheet(context, ref),
        child: Scaffold(
          backgroundColor: t.background,
          appBar: AppBar(
            backgroundColor: t.surface,
            toolbarHeight: 56,
            shape: Border(bottom: BorderSide(color: t.border)),
            titleSpacing: OrbitSpacing.md,
            title: Row(
              children: [
                const OrbitLogoMark(size: 28),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    mobileTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OrbitTypography.cardTitle(context).copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Search & Jump',
                icon: Icon(Icons.search_rounded, color: t.textPrimary),
                onPressed: () => showOrbitCommandPalette(
                  context: context,
                  ref: ref,
                  isAdmin: isAdmin,
                  onOpenAi: () => _openAiSheet(context, ref),
                ),
              ),
              IconButton(
                tooltip: 'Quick Create',
                icon: Icon(Icons.add_circle_outline_rounded,
                    color: t.textPrimary),
                onPressed: () => _openQuickCreateSheet(context, ref),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Center(
                  child: RepaintBoundary(
                    child: ObsidianMoonToggle(width: 56),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            bottom: false,
            child: stageBody,
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: t.surface,
              border: Border(top: BorderSide(color: t.border)),
            ),
            child: NavigationBar(
              height: 66,
              selectedIndex: mobileNavIdx,
              onDestinationSelected: (idx) {
                switch (idx) {
                  case 0:
                    _navigateDestination(
                      context,
                      ref,
                      OrbitRootDestination.overview,
                      isDesktop: false,
                    );
                    break;
                  case 1:
                    _navigateDestination(
                      context,
                      ref,
                      OrbitRootDestination.academics,
                      isDesktop: false,
                    );
                    break;
                  case 2:
                    _navigateDestination(
                      context,
                      ref,
                      OrbitRootDestination.freelance,
                      isDesktop: false,
                    );
                    break;
                  case 3:
                    _navigateDestination(
                      context,
                      ref,
                      OrbitRootDestination.messages,
                      isDesktop: false,
                    );
                    break;
                  case 4:
                    _navigateDestination(
                      context,
                      ref,
                      OrbitRootDestination.profile,
                      isDesktop: false,
                    );
                    break;
                }
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.school_outlined),
                  selectedIcon: Icon(Icons.school_rounded),
                  label: 'Academics',
                ),
                NavigationDestination(
                  icon: Icon(Icons.work_outline_rounded),
                  selectedIcon: Icon(Icons.work_rounded),
                  label: 'Freelance',
                ),
                NavigationDestination(
                  icon: Icon(Icons.chat_bubble_outline_rounded),
                  selectedIcon: Icon(Icons.chat_bubble_rounded),
                  label: 'Messages',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Account',
                ),
              ],
            ),
          ),
        ),
      ),
    );
      },
    );
  }

  Widget _buildActiveStage({
    required BuildContext context,
    required WidgetRef ref,
    required OrbitRootDestination dest,
    required bool isDesktop,
    required dynamic user,
    required bool isAdmin,
  }) {
    switch (dest) {
      case OrbitRootDestination.academics:
        return const CampusAcademicsScreen(embedded: true);
      case OrbitRootDestination.freelance:
        return CampusFreelanceScreen(
          embedded: true,
          user: user,
          isAdminCapable: isAdmin,
        );
      case OrbitRootDestination.messages:
        return const CampusChatScreen();
      case OrbitRootDestination.copilot:
        return const AtlasCopilotScreen(isModal: false);
      case OrbitRootDestination.admin:
        return AdminConsoleView(user: user);
      case OrbitRootDestination.profile:
        return _AccountProfileWorkspace(
          user: user,
          isAdmin: isAdmin,
          onOpenAdmin: () => _navigateDestination(
            context,
            ref,
            OrbitRootDestination.admin,
            isDesktop: isDesktop,
          ),
          onOpenAi: () => _navigateDestination(
            context,
            ref,
            OrbitRootDestination.copilot,
            isDesktop: isDesktop,
          ),
        );
      case OrbitRootDestination.overview:
        return OrbitOverviewWorkspace(
          user: user,
          onOpenDestination: (target, {academicsTab, freelanceTab}) =>
              _navigateDestination(
            context,
            ref,
            target,
            academicsTab: academicsTab,
            freelanceTab: freelanceTab,
            isDesktop: isDesktop,
          ),
          onOpenAi: () => isDesktop
              ? _navigateDestination(
                  context,
                  ref,
                  OrbitRootDestination.copilot,
                  isDesktop: true,
                )
              : _openAiSheet(context, ref),
        );
    }
  }
}

class _DesktopPrimaryRail extends StatelessWidget {
  const _DesktopPrimaryRail({
    required this.activeDest,
    required this.isAdmin,
    required this.user,
    required this.onSelect,
    required this.onOpenSettings,
  });

  final OrbitRootDestination activeDest;
  final bool isAdmin;
  final dynamic user;
  final ValueChanged<OrbitRootDestination> onSelect;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final items = [
      (
        dest: OrbitRootDestination.overview,
        label: 'Overview',
        icon: Icons.space_dashboard_outlined,
        activeIcon: Icons.space_dashboard_rounded,
      ),
      (
        dest: OrbitRootDestination.academics,
        label: 'Academics',
        icon: Icons.school_outlined,
        activeIcon: Icons.school_rounded,
      ),
      (
        dest: OrbitRootDestination.freelance,
        label: 'Freelance',
        icon: Icons.work_outline_rounded,
        activeIcon: Icons.work_rounded,
      ),
      (
        dest: OrbitRootDestination.messages,
        label: 'Messages',
        icon: Icons.chat_bubble_outline_rounded,
        activeIcon: Icons.chat_bubble_rounded,
      ),
      (
        dest: OrbitRootDestination.copilot,
        label: 'Atlas AI',
        icon: Icons.auto_awesome_outlined,
        activeIcon: Icons.auto_awesome_rounded,
      ),
      if (isAdmin)
        (
          dest: OrbitRootDestination.admin,
          label: 'Admin',
          icon: Icons.admin_panel_settings_outlined,
          activeIcon: Icons.admin_panel_settings_rounded,
        ),
    ];

    return Container(
      width: 72,
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(right: BorderSide(color: t.border)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(OrbitRootDestination.overview),
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: NorthstarLogo(size: 32, mode: NorthstarLogoMode.idle),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: items.map((item) {
                final selected = item.dest == activeDest;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Tooltip(
                    message: item.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(OrbitRadius.md),
                      onTap: () => onSelect(item.dest),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: selected ? t.primarySoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(OrbitRadius.md),
                          border: Border.all(
                            color: selected
                                ? t.primary.withValues(alpha: 0.30)
                                : Colors.transparent,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              selected ? item.activeIcon : item.icon,
                              size: 20,
                              color: selected ? t.primary : t.textSecondary,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected ? t.primary : t.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Tooltip(
            message: 'Appearance & Studio',
            child: IconButton(
              onPressed: onOpenSettings,
              icon: Icon(Icons.tune_rounded, color: t.textSecondary),
            ),
          ),
          const SizedBox(height: 4),
          Tooltip(
            message: 'Account & Profile',
            child: InkWell(
              borderRadius: BorderRadius.circular(OrbitRadius.pill),
              onTap: () => onSelect(OrbitRootDestination.profile),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: activeDest == OrbitRootDestination.profile
                        ? t.primary
                        : t.border,
                    width: 2,
                  ),
                ),
                child: CircleAvatarWidget(
                  avatarUrl: user?.avatarUrl as String?,
                  name: ((user?.fullName as String?) ?? '').trim().isEmpty
                      ? 'N'
                      : (user?.fullName as String).trim(),
                  size: 32,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}

class _DesktopSecondarySidebar extends StatelessWidget {
  const _DesktopSecondarySidebar({
    required this.dest,
    required this.academics,
    required this.freelance,
    required this.academicsTab,
    required this.freelanceTab,
    required this.isAdmin,
    required this.onSelectAcademicsTab,
    required this.onSelectFreelanceTab,
    required this.onSwitchMode,
    required this.onOpenDestination,
    required this.onOpenQuickCreate,
  });

  final OrbitRootDestination dest;
  final AcademicsService academics;
  final FreelanceService freelance;
  final int academicsTab;
  final int freelanceTab;
  final bool isAdmin;
  final ValueChanged<int> onSelectAcademicsTab;
  final ValueChanged<int> onSelectFreelanceTab;
  final ValueChanged<String> onSwitchMode;
  final ValueChanged<OrbitRootDestination> onOpenDestination;
  final VoidCallback onOpenQuickCreate;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return Container(
      width: 232,
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(right: BorderSide(color: t.border)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 20),
        children: [
          if (dest == OrbitRootDestination.academics) ...[
            Text('ACADEMICS', style: OrbitTypography.eyebrow(context)),
            const SizedBox(height: 8),
            for (final item in [
              (9, 'Overview', Icons.dashboard_customize_outlined),
              (0, 'Timetable', Icons.calendar_today_outlined),
              (1, 'Attendance (${academics.attendance.length})',
                  Icons.verified_user_outlined),
              (11, 'Courses & Subjects', Icons.menu_book_outlined),
              (4, 'Assignments (${academics.assignments.length})',
                  Icons.assignment_outlined),
              (3, 'Personal Tasks (${academics.tasks.where((x) => !x.isCompleted).length})',
                  Icons.task_alt_rounded),
              (5, 'Exams & Practicals', Icons.school_outlined),
              (6, 'Resources & Q&A', Icons.folder_copy_outlined),
              (2, 'Notices (${academics.notices.length})',
                  Icons.campaign_outlined),
              (7, 'Campus Events', Icons.celebration_outlined),
              (8, 'Campus Desk', Icons.support_agent_outlined),
              (10, 'Academic Calendar', Icons.event_note_outlined),
              (12, 'Student Profile', Icons.badge_outlined),
              (13, 'Gmail & Sync', Icons.sync_rounded),
            ])
              _SidebarRow(
                icon: item.$3,
                label: item.$2,
                selected: academicsTab == item.$1,
                onTap: () => onSelectAcademicsTab(item.$1),
              ),
          ] else if (dest == OrbitRootDestination.freelance) ...[
            Text('WORKSPACE ROLE', style: OrbitTypography.eyebrow(context)),
            const SizedBox(height: 8),
            OrbitSegmentedTabs<String>(
              selectedValue: freelance.activeWorkspaceMode == 'ADMIN' && !isAdmin
                  ? 'FREELANCER'
                  : freelance.activeWorkspaceMode,
              onChanged: onSwitchMode,
              items: const [
                (value: 'FREELANCER', label: 'Talent', icon: null),
                (value: 'CLIENT', label: 'Client', icon: null),
                (value: 'AGENCY', label: 'Agency', icon: null),
              ],
            ),
            const SizedBox(height: 16),
            Text('FREELANCE NAVIGATION',
                style: OrbitTypography.eyebrow(context)),
            const SizedBox(height: 8),
            for (final item in _freelanceItemsForMode(
              freelance.activeWorkspaceMode,
              freelance,
              isAdmin,
            ))
              _SidebarRow(
                icon: item.$3,
                label: item.$2,
                selected: freelanceTab == item.$1,
                onTap: () => onSelectFreelanceTab(item.$1),
              ),
          ] else ...[
            Text('WORKSPACE NAVIGATION', style: OrbitTypography.eyebrow(context)),
            const SizedBox(height: 8),
            _SidebarRow(
              icon: Icons.space_dashboard_outlined,
              label: 'Home Overview',
              selected: dest == OrbitRootDestination.overview,
              onTap: () => onOpenDestination(OrbitRootDestination.overview),
            ),
            _SidebarRow(
              icon: Icons.school_outlined,
              label: 'Academics Hub',
              selected: dest == OrbitRootDestination.academics,
              onTap: () => onOpenDestination(OrbitRootDestination.academics),
            ),
            _SidebarRow(
              icon: Icons.work_outline_rounded,
              label: 'Freelance Marketplace',
              selected: dest == OrbitRootDestination.freelance,
              onTap: () => onOpenDestination(OrbitRootDestination.freelance),
            ),
            _SidebarRow(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Messages & Calls',
              selected: dest == OrbitRootDestination.messages,
              onTap: () => onOpenDestination(OrbitRootDestination.messages),
            ),
            _SidebarRow(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Financial Centre',
              selected: false,
              onTap: () {
                onSelectFreelanceTab(3);
                onOpenDestination(OrbitRootDestination.freelance);
              },
            ),
            if (isAdmin)
              _SidebarRow(
                icon: Icons.admin_panel_settings_outlined,
                label: 'Admin Console',
                selected: dest == OrbitRootDestination.admin,
                onTap: () => onOpenDestination(OrbitRootDestination.admin),
              ),
            const SizedBox(height: 16),
            Text('FREELANCE MODE', style: OrbitTypography.eyebrow(context)),
            const SizedBox(height: 8),
            for (final mode in [
              ('FREELANCER', 'Freelancer', Icons.laptop_mac_rounded),
              ('CLIENT', 'Client', Icons.business_center_outlined),
              ('AGENCY', 'Agency', Icons.apartment_rounded),
              if (isAdmin) ('ADMIN', 'Admin', Icons.shield_outlined),
            ])
              _SidebarRow(
                icon: mode.$3,
                label: mode.$2,
                selected: freelance.activeWorkspaceMode == mode.$1,
                onTap: () => onSwitchMode(mode.$1),
              ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onOpenQuickCreate,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Quick Create'),
            ),
          ],
        ],
      ),
    );
  }

  List<(int, String, IconData)> _freelanceItemsForMode(
    String mode,
    FreelanceService service,
    bool isAdmin,
  ) {
    if (mode == 'CLIENT') {
      return [
        (4, 'Client Studio (${service.myJobs.length})', Icons.business_center_outlined),
        (5, 'Hire Talent (${service.publicTalent.length})', Icons.people_alt_outlined),
        (9, 'Explore Services & AI', Icons.storefront_outlined),
        (1, 'Contracts (${service.contracts.length})', Icons.shield_outlined),
        (3, 'Billing & Wallet', Icons.account_balance_wallet_outlined),
        (2, 'All Marketplace Jobs', Icons.public_rounded),
        if (isAdmin) (8, 'Marketplace Admin', Icons.admin_panel_settings_outlined),
      ];
    }
    if (mode == 'AGENCY') {
      return [
        (6, 'Agency Studio (${service.organizations.length})', Icons.apartment_rounded),
        (1, 'Team Contracts (${service.contracts.length})', Icons.shield_outlined),
        (7, 'Analytics & Profile', Icons.analytics_outlined),
        (3, 'Revenue & Wallet', Icons.account_balance_wallet_outlined),
        (5, 'Talent Roster', Icons.people_alt_outlined),
        (2, 'Marketplace Jobs', Icons.public_rounded),
        if (isAdmin) (8, 'Marketplace Admin', Icons.admin_panel_settings_outlined),
      ];
    }
    return [
      (2, 'Find Jobs (${service.marketplaceJobs.length})', Icons.public_rounded),
      (9, 'Services & AI', Icons.storefront_outlined),
      (0, 'Campus Gigs (${service.gigs.length})', Icons.bolt_rounded),
      (1, 'Escrow Contracts (${service.contracts.length})', Icons.shield_outlined),
      (3, 'Finance & Payouts', Icons.account_balance_wallet_outlined),
      (7, 'Profile & Analytics', Icons.analytics_outlined),
      (5, 'Talent Network', Icons.people_alt_outlined),
      if (isAdmin) (8, 'Marketplace Admin', Icons.admin_panel_settings_outlined),
    ];
  }
}

class _SidebarRow extends StatelessWidget {
  const _SidebarRow({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(OrbitRadius.sm),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? t.primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(OrbitRadius.sm),
              border: Border.all(
                color: selected
                    ? t.primary.withValues(alpha: 0.25)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? t.primary : t.textSecondary,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? t.primary : t.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopTopToolbar extends StatelessWidget {
  const _DesktopTopToolbar({
    required this.dest,
    required this.academics,
    required this.freelance,
    required this.academicsTab,
    required this.freelanceTab,
    required this.sidebarExpanded,
    required this.isAdmin,
    required this.onToggleSidebar,
    required this.onOpenCommandPalette,
    required this.onSwitchMode,
    required this.onOpenNotifications,
    required this.onOpenQuickCreate,
    required this.onOpenProfile,
    required this.user,
  });

  final OrbitRootDestination dest;
  final AcademicsService academics;
  final FreelanceService freelance;
  final int academicsTab;
  final int freelanceTab;
  final bool sidebarExpanded;
  final bool isAdmin;
  final VoidCallback onToggleSidebar;
  final VoidCallback onOpenCommandPalette;
  final ValueChanged<String> onSwitchMode;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenQuickCreate;
  final VoidCallback onOpenProfile;
  final dynamic user;

  String _breadcrumbLabel() {
    switch (dest) {
      case OrbitRootDestination.overview:
        return 'Northstar  /  Overview';
      case OrbitRootDestination.academics:
        return 'Northstar  /  Academics  /  ${academics.selectedBranch} Sem ${academics.selectedSemester}';
      case OrbitRootDestination.freelance:
        return 'Northstar  /  Freelance  /  ${freelance.activeWorkspaceMode}';
      case OrbitRootDestination.messages:
        return 'Northstar  /  Messages';
      case OrbitRootDestination.copilot:
        return 'Northstar  /  Atlas AI Copilot';
      case OrbitRootDestination.profile:
        return 'Northstar  /  Account & Profile';
      case OrbitRootDestination.admin:
        return 'Northstar  /  Institutional Admin';
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: OrbitSpacing.md),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          if (dest != OrbitRootDestination.messages &&
              dest != OrbitRootDestination.copilot)
            IconButton(
              tooltip: sidebarExpanded ? 'Collapse sidebar (Ctrl+B)' : 'Expand sidebar (Ctrl+B)',
              icon: Icon(
                sidebarExpanded
                    ? Icons.menu_open_rounded
                    : Icons.menu_rounded,
                size: 19,
                color: t.textSecondary,
              ),
              onPressed: onToggleSidebar,
            ),
          Expanded(
            child: Text(
              _breadcrumbLabel(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OrbitTypography.bodyMedium(context),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(OrbitRadius.md),
            onTap: onOpenCommandPalette,
            child: Container(
              width: 230,
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: t.surfaceSecondary,
                borderRadius: BorderRadius.circular(OrbitRadius.md),
                border: Border.all(color: t.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 16, color: t.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Jump or search...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: OrbitTypography.meta(context),
                    ),
                  ),
                  OrbitBadgePill(label: 'Ctrl+K'),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            tooltip: 'Quick Create',
            icon: Icon(Icons.add_box_outlined, size: 19, color: t.textPrimary),
            onPressed: onOpenQuickCreate,
          ),
          IconButton(
            tooltip: 'Campus Notices (${academics.notices.length})',
            icon: Badge(
              isLabelVisible: academics.notices.isNotEmpty,
              label: Text('${academics.notices.length}'),
              child: Icon(
                Icons.notifications_none_rounded,
                size: 19,
                color: t.textPrimary,
              ),
            ),
            onPressed: onOpenNotifications,
          ),
          const SizedBox(width: 6),
          RepaintBoundary(
            child: ObsidianMoonToggle(width: 60),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(OrbitRadius.pill),
            onTap: onOpenProfile,
            child: CircleAvatarWidget(
              avatarUrl: user?.avatarUrl as String?,
              name: ((user?.fullName as String?) ?? '').trim().isEmpty
                  ? 'N'
                  : (user?.fullName as String).trim(),
              size: 32,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(OrbitRadius.md),
      ),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: t.isDark ? 0.18 : 0.10),
          borderRadius: BorderRadius.circular(OrbitRadius.sm),
        ),
        child: Icon(icon, size: 19, color: iconColor),
      ),
      title: Text(title, style: OrbitTypography.bodyMedium(context)),
      subtitle: Text(subtitle, style: OrbitTypography.meta(context)),
      trailing: Icon(Icons.chevron_right_rounded, color: t.textMuted),
      onTap: onTap,
    );
  }
}

class _AccountProfileWorkspace extends ConsumerWidget {
  const _AccountProfileWorkspace({
    required this.user,
    required this.isAdmin,
    required this.onOpenAdmin,
    required this.onOpenAi,
  });

  final dynamic user;
  final bool isAdmin;
  final VoidCallback onOpenAdmin;
  final VoidCallback onOpenAi;

  Future<void> _openEditDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl =
        TextEditingController(text: (user?.fullName as String?) ?? '');
    final branchCtrl =
        TextEditingController(text: (user?.branch as String?) ?? 'CSE');
    final semCtrl =
        TextEditingController(text: ((user?.semester as int?) ?? 1).toString());
    final sectionCtrl =
        TextEditingController(text: (user?.section as String?) ?? 'A');
    final rollCtrl =
        TextEditingController(text: (user?.rollNumber as String?) ?? '');
    final cgpaCtrl = TextEditingController(
      text: user?.cgpa != null ? user.cgpa.toString() : '',
    );
    final bioCtrl = TextEditingController(text: (user?.bio as String?) ?? '');
    bool saving = false;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit Academic Profile'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full Name'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: branchCtrl,
                          decoration: const InputDecoration(labelText: 'Branch'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: semCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'Semester'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: sectionCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Section'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: cgpaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(labelText: 'CGPA'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: rollCtrl,
                    decoration: const InputDecoration(labelText: 'Roll Number'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bioCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Bio / Focus'),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      err!,
                      style: TextStyle(color: ctx.orbit.error, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      final sem = int.tryParse(semCtrl.text.trim());
                      final cgpa = double.tryParse(cgpaCtrl.text.trim());
                      final error = await ref
                          .read(authControllerProvider.notifier)
                          .updateProfileFields({
                        if (nameCtrl.text.trim().isNotEmpty)
                          'fullName': nameCtrl.text.trim(),
                        if (branchCtrl.text.trim().isNotEmpty)
                          'branch': branchCtrl.text.trim(),
                        'semester': ?sem,
                        if (sectionCtrl.text.trim().isNotEmpty)
                          'section': sectionCtrl.text.trim(),
                        if (rollCtrl.text.trim().isNotEmpty)
                          'rollNumber': rollCtrl.text.trim(),
                        'cgpa': ?cgpa,
                        'bio': bioCtrl.text.trim(),
                      });
                      if (!ctx.mounted) return;
                      if (error == null) {
                        Navigator.pop(ctx);
                      } else {
                        setDialogState(() {
                          saving = false;
                          err = error;
                        });
                      }
                    },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    branchCtrl.dispose();
    semCtrl.dispose();
    sectionCtrl.dispose();
    rollCtrl.dispose();
    cgpaCtrl.dispose();
    bioCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (user == null) return const SizedBox.shrink();
    final t = context.orbit;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(OrbitSpacing.md),
          children: [
            OrbitSurfaceCard(
              padding: const EdgeInsets.all(OrbitSpacing.lg),
              child: Column(
                children: [
                  CircleAvatarWidget(
                    avatarUrl: user.avatarUrl as String?,
                    name: (user.fullName as String).isEmpty
                        ? 'N'
                        : user.fullName as String,
                    size: 68,
                  ),
                  const SizedBox(height: OrbitSpacing.sm),
                  Text(
                    user.fullName as String,
                    style: OrbitTypography.sectionTitle(context),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.email as String,
                    style: OrbitTypography.secondary(context),
                  ),
                  if (user.universityName != null) ...[
                    const SizedBox(height: 6),
                    OrbitBadgePill(
                      label: user.universityName as String,
                      icon: Icons.school_outlined,
                      tone: OrbitSemanticTone.indigo,
                    ),
                  ],
                  const SizedBox(height: OrbitSpacing.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      OrbitBadgePill(
                        label: '${user.role} · ${user.accountType}',
                      ),
                      if (user.branch != null)
                        OrbitBadgePill(
                          label:
                              '${user.branch}${user.semester != null ? ' · Sem ${user.semester}' : ''}',
                          tone: OrbitSemanticTone.blue,
                        ),
                    ],
                  ),
                  const SizedBox(height: OrbitSpacing.md),
                  FilledButton.icon(
                    onPressed: () => _openEditDialog(context, ref),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit Academic Profile'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: OrbitSpacing.md),
            OrbitSurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.auto_awesome_outlined, color: t.primary),
                    title: Text('Atlas AI Copilot',
                        style: OrbitTypography.bodyMedium(context)),
                    subtitle: Text(
                      'Open intelligent workspace assistant',
                      style: OrbitTypography.meta(context),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, color: t.textMuted),
                    onTap: onOpenAi,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.tune_rounded, color: t.secondaryBlue),
                    title: Text('Appearance & Companion Studio',
                        style: OrbitTypography.bodyMedium(context)),
                    subtitle: Text(
                      'Dark mode, accent colors & companion persona',
                      style: OrbitTypography.meta(context),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, color: t.textMuted),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MochiSettingsScreen(),
                        ),
                      );
                    },
                  ),
                  if (isAdmin) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.admin_panel_settings_outlined,
                          color: t.warning),
                      title: Text('Governance & Admin Console',
                          style: OrbitTypography.bodyMedium(context)),
                      subtitle: Text(
                        'Member directory, disputes and escrow reconciliation',
                        style: OrbitTypography.meta(context),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: t.textMuted),
                      onTap: onOpenAdmin,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: OrbitSpacing.lg),
            OutlinedButton.icon(
              icon: Icon(Icons.logout_rounded, color: t.error),
              label: Text('Sign Out', style: TextStyle(color: t.error)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: t.error.withValues(alpha: 0.5)),
              ),
              onPressed: () => ref.read(authControllerProvider.notifier).logout(),
            ),
          ],
        ),
      ),
    );
  }
}
