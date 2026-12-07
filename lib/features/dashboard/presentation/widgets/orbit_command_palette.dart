import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/design_system/orbit_components.dart';
import 'package:campus_mobile/core/design_system/orbit_tokens.dart';
import 'package:campus_mobile/core/theme/app_theme.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/academics/presentation/widgets/academics_dialogs.dart';
import 'package:campus_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:campus_mobile/features/freelance/data/services/freelance_service.dart';
import 'package:campus_mobile/features/settings/presentation/screens/mochi_settings_screen.dart';
import '../controllers/shell_nav_provider.dart';

class _CommandEntry {
  const _CommandEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.group,
    required this.icon,
    required this.onTrigger,
    this.shortcutHint,
  });

  final String id;
  final String title;
  final String subtitle;
  final String group;
  final IconData icon;
  final VoidCallback onTrigger;
  final String? shortcutHint;
}

Future<void> showOrbitCommandPalette({
  required BuildContext context,
  required WidgetRef ref,
  required VoidCallback onOpenAi,
  bool isAdmin = false,
}) {
  return showOrbitAdaptiveModal<void>(
    context: context,
    desktopMaxWidth: 560,
    builder: (ctx) => _OrbitCommandPaletteDialog(
      ref: ref,
      parentContext: context,
      onOpenAi: onOpenAi,
      isAdmin: isAdmin,
    ),
  );
}

class _OrbitCommandPaletteDialog extends StatefulWidget {
  const _OrbitCommandPaletteDialog({
    required this.ref,
    required this.parentContext,
    required this.onOpenAi,
    required this.isAdmin,
  });

  final WidgetRef ref;
  final BuildContext parentContext;
  final VoidCallback onOpenAi;
  final bool isAdmin;

  @override
  State<_OrbitCommandPaletteDialog> createState() =>
      _OrbitCommandPaletteDialogState();
}

class _OrbitCommandPaletteDialogState
    extends State<_OrbitCommandPaletteDialog> {
  final _ctrl = TextEditingController();
  final _focusNode = FocusNode();
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _go(OrbitRootDestination dest, {int? academicsTab, int? freelanceTab}) {
    Navigator.of(context).pop();
    if (academicsTab != null) {
      widget.ref.read(orbitAcademicsSectionProvider.notifier).state =
          academicsTab;
    }
    if (freelanceTab != null) {
      widget.ref.read(orbitFreelanceSectionProvider.notifier).state =
          freelanceTab;
    }
    widget.ref.read(orbitRootDestinationProvider.notifier).state = dest;
  }

  Future<void> _switchRole(String mode, int targetTab) async {
    Navigator.of(context).pop();
    final fs = widget.ref.read(freelanceServiceProvider);
    await fs.switchWorkspaceMode(mode);
    try {
      await widget.ref
          .read(authControllerProvider.notifier)
          .switchWorkspaceMode(mode);
    } catch (_) {}
    widget.ref.read(orbitFreelanceSectionProvider.notifier).state = targetTab;
    widget.ref.read(orbitRootDestinationProvider.notifier).state =
        OrbitRootDestination.freelance;
  }

  List<_CommandEntry> _buildEntries() {
    final academics = widget.ref.read(academicsServiceProvider);
    return [
      _CommandEntry(
        id: 'nav-overview',
        title: 'Workspace Overview',
        subtitle: 'Combined academic pulse and marketplace metrics',
        group: 'Navigation',
        icon: Icons.space_dashboard_outlined,
        shortcutHint: 'Ctrl+1',
        onTrigger: () => _go(OrbitRootDestination.overview),
      ),
      _CommandEntry(
        id: 'nav-academics',
        title: 'Academics Hub',
        subtitle: 'Courses, attendance, timetable, assignments and exams',
        group: 'Academics',
        icon: Icons.school_outlined,
        shortcutHint: 'Ctrl+2',
        onTrigger: () =>
            _go(OrbitRootDestination.academics, academicsTab: 9),
      ),
      _CommandEntry(
        id: 'acad-timetable',
        title: 'Class Timetable',
        subtitle: 'Daily schedule and weekly class grid',
        group: 'Academics',
        icon: Icons.calendar_today_outlined,
        onTrigger: () =>
            _go(OrbitRootDestination.academics, academicsTab: 0),
      ),
      _CommandEntry(
        id: 'acad-attendance',
        title: 'Attendance Tracker',
        subtitle: 'Subject percentages and 75% recovery buffer',
        group: 'Academics',
        icon: Icons.verified_user_outlined,
        onTrigger: () =>
            _go(OrbitRootDestination.academics, academicsTab: 1),
      ),
      _CommandEntry(
        id: 'acad-assignments',
        title: 'Assignments & Tasks',
        subtitle: 'Coursework deadlines and personal checklists',
        group: 'Academics',
        icon: Icons.assignment_outlined,
        onTrigger: () =>
            _go(OrbitRootDestination.academics, academicsTab: 4),
      ),
      _CommandEntry(
        id: 'acad-exams',
        title: 'Exams & Practicals',
        subtitle: 'Upcoming exam halls and lab completion status',
        group: 'Academics',
        icon: Icons.fact_check_outlined,
        onTrigger: () =>
            _go(OrbitRootDestination.academics, academicsTab: 5),
      ),
      _CommandEntry(
        id: 'acad-resources',
        title: 'Notes, PYQs & Resources',
        subtitle: 'Shared study material and course Q&A forum',
        group: 'Academics',
        icon: Icons.folder_copy_outlined,
        onTrigger: () =>
            _go(OrbitRootDestination.academics, academicsTab: 6),
      ),
      _CommandEntry(
        id: 'nav-freelance-jobs',
        title: 'Find Jobs & Marketplace',
        subtitle: 'Browse client briefs, hourly & milestone work',
        group: 'Freelance',
        icon: Icons.work_outline_rounded,
        shortcutHint: 'Ctrl+3',
        onTrigger: () =>
            _go(OrbitRootDestination.freelance, freelanceTab: 2),
      ),
      _CommandEntry(
        id: 'nav-freelance-services',
        title: 'Explore Services & Workflow AI',
        subtitle: '3-tier packages, active orders, and AI drafting',
        group: 'Freelance',
        icon: Icons.storefront_outlined,
        onTrigger: () =>
            _go(OrbitRootDestination.freelance, freelanceTab: 9),
      ),
      _CommandEntry(
        id: 'nav-freelance-contracts',
        title: 'Contracts & Escrow Rooms',
        subtitle: 'Milestones, deliverables, time logs and disputes',
        group: 'Freelance',
        icon: Icons.shield_outlined,
        onTrigger: () =>
            _go(OrbitRootDestination.freelance, freelanceTab: 1),
      ),
      _CommandEntry(
        id: 'nav-freelance-wallet',
        title: 'Financial Centre & Payouts',
        subtitle: 'Available balance, GST invoices and withdrawals',
        group: 'Freelance',
        icon: Icons.account_balance_wallet_outlined,
        onTrigger: () =>
            _go(OrbitRootDestination.freelance, freelanceTab: 3),
      ),
      _CommandEntry(
        id: 'nav-freelance-talent',
        title: 'Hire Talent Directory',
        subtitle: 'Discover verified specialists, portfolios and skills',
        group: 'Freelance',
        icon: Icons.people_alt_outlined,
        onTrigger: () =>
            _go(OrbitRootDestination.freelance, freelanceTab: 5),
      ),
      _CommandEntry(
        id: 'nav-messages',
        title: 'Messages & Voice Rooms',
        subtitle: 'Direct chats, channels and LiveKit audio/video calls',
        group: 'Communication',
        icon: Icons.chat_bubble_outline_rounded,
        shortcutHint: 'Ctrl+4',
        onTrigger: () => _go(OrbitRootDestination.messages),
      ),
      _CommandEntry(
        id: 'nav-copilot',
        title: 'Atlas AI Copilot',
        subtitle: 'Ask about schedules, research, proposals or code',
        group: 'AI & Tools',
        icon: Icons.auto_awesome_outlined,
        shortcutHint: 'Ctrl+5',
        onTrigger: () {
          Navigator.of(context).pop();
          widget.onOpenAi();
        },
      ),
      _CommandEntry(
        id: 'role-freelancer',
        title: 'Switch Role: Freelancer',
        subtitle: 'Scope Freelance Hub to jobs, services & contracts',
        group: 'Workspace Role',
        icon: Icons.laptop_mac_rounded,
        onTrigger: () => _switchRole('FREELANCER', 2),
      ),
      _CommandEntry(
        id: 'role-client',
        title: 'Switch Role: Client',
        subtitle: 'Scope Freelance Hub to hiring, briefs & proposals',
        group: 'Workspace Role',
        icon: Icons.business_center_outlined,
        onTrigger: () => _switchRole('CLIENT', 4),
      ),
      _CommandEntry(
        id: 'role-agency',
        title: 'Switch Role: Agency',
        subtitle: 'Scope Freelance Hub to team studio & revenue splits',
        group: 'Workspace Role',
        icon: Icons.apartment_rounded,
        onTrigger: () => _switchRole('AGENCY', 6),
      ),
      if (widget.isAdmin)
        _CommandEntry(
          id: 'nav-admin',
          title: 'Governance & Admin Console',
          subtitle: 'University directory, disputes and escrow reconciliation',
          group: 'Administration',
          icon: Icons.admin_panel_settings_outlined,
          onTrigger: () => _go(OrbitRootDestination.admin),
        ),
      _CommandEntry(
        id: 'act-add-task',
        title: 'Create Personal Academic Task',
        subtitle: 'Add a tracked task to your planner',
        group: 'Quick Actions',
        icon: Icons.add_task_rounded,
        onTrigger: () {
          Navigator.of(context).pop();
          showCreateTaskDialog(widget.parentContext, academics);
        },
      ),
      _CommandEntry(
        id: 'act-toggle-theme',
        title: 'Toggle Dark / Light Appearance',
        subtitle: 'Switch between Northstar Orbit Light and Dark themes',
        group: 'Quick Actions',
        icon: Icons.contrast_rounded,
        onTrigger: () {
          Navigator.of(context).pop();
          widget.ref.read(appThemeProvider.notifier).toggleDarkMode();
        },
      ),
      _CommandEntry(
        id: 'act-settings',
        title: 'Companion & Appearance Studio',
        subtitle: 'Configure Atlas/Mochi settings and theme accents',
        group: 'Quick Actions',
        icon: Icons.tune_rounded,
        onTrigger: () {
          Navigator.of(context).pop();
          Navigator.of(widget.parentContext).push(
            MaterialPageRoute(builder: (_) => const MochiSettingsScreen()),
          );
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final query = _ctrl.text.trim().toLowerCase();
    final entries = _buildEntries().where((e) {
      if (query.isEmpty) return true;
      return e.title.toLowerCase().contains(query) ||
          e.subtitle.toLowerCase().contains(query) ||
          e.group.toLowerCase().contains(query);
    }).toList();

    final safeIdx =
        entries.isEmpty ? 0 : _selected.clamp(0, entries.length - 1);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () {
          if (entries.isNotEmpty) {
            setState(() => _selected = (safeIdx + 1) % entries.length);
          }
        },
        const SingleActivator(LogicalKeyboardKey.arrowUp): () {
          if (entries.isNotEmpty) {
            setState(() =>
                _selected = (safeIdx - 1 + entries.length) % entries.length);
          }
        },
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (entries.isNotEmpty) entries[safeIdx].onTrigger();
        },
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: Padding(
        padding: const EdgeInsets.all(OrbitSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _ctrl,
              focusNode: _focusNode,
              onChanged: (_) => setState(() => _selected = 0),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                hintText: 'Jump to screen, workspace role, or action...',
                suffixIcon: OrbitBreakpoints.isDesktop(context)
                    ? Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            'ESC',
                            style: OrbitTypography.meta(context),
                          ),
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: OrbitSpacing.sm),
            Flexible(
              child: entries.isEmpty
                  ? const OrbitEmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No matching commands',
                      message:
                          'Try searching for timetable, attendance, jobs, contracts, or wallet.',
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 4),
                      itemBuilder: (context, index) {
                        final item = entries[index];
                        final active = index == safeIdx;
                        return InkWell(
                          borderRadius: BorderRadius.circular(OrbitRadius.md),
                          onTap: item.onTrigger,
                          onHover: (hover) {
                            if (hover) setState(() => _selected = index);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: OrbitSpacing.sm,
                              vertical: OrbitSpacing.xs + 2,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  active ? t.primarySoft : Colors.transparent,
                              borderRadius:
                                  BorderRadius.circular(OrbitRadius.md),
                              border: Border.all(
                                color: active
                                    ? t.primary.withValues(alpha: 0.35)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? t.primary.withValues(alpha: 0.14)
                                        : t.surfaceSecondary,
                                    borderRadius:
                                        BorderRadius.circular(OrbitRadius.sm),
                                  ),
                                  child: Icon(
                                    item.icon,
                                    size: 17,
                                    color:
                                        active ? t.primary : t.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: OrbitSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: OrbitTypography.bodyMedium(
                                            context),
                                      ),
                                      Text(
                                        '${item.group} · ${item.subtitle}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: OrbitTypography.meta(context),
                                      ),
                                    ],
                                  ),
                                ),
                                if (item.shortcutHint != null &&
                                    OrbitBreakpoints.isDesktop(context)) ...[
                                  const SizedBox(width: 8),
                                  OrbitBadgePill(label: item.shortcutHint!),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
