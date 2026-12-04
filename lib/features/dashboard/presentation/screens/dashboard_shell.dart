import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import 'package:campus_mobile/core/services/activity_tracker.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/academics/presentation/screens/campus_academics_screen.dart';
import 'package:campus_mobile/features/academics/presentation/widgets/academics_dialogs.dart';
import 'package:campus_mobile/features/admin/presentation/views/admin_console_view.dart';
import 'package:campus_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:campus_mobile/features/copilot/presentation/screens/mochi_copilot_sheet.dart';
import 'package:campus_mobile/features/settings/presentation/screens/mochi_settings_screen.dart';
import 'package:campus_mobile/shared/widgets/northstar_logo.dart';
import 'package:campus_mobile/shared/widgets/obsidian_moon_toggle.dart';
import 'package:campus_mobile/shared/widgets/pastel_bento_widgets.dart';
import '../widgets/desktop_bento_dashboard.dart';
import '../widgets/edge_switcher_overlay.dart';
import '../widgets/mobile_pastel_home.dart';
import 'module_screens.dart';

final bottomNavIndexProvider = StateProvider<int>((ref) => 0);

class DashboardShell extends ConsumerWidget {
  const DashboardShell({super.key});

  void _navigateToModule(BuildContext context, WidgetRef ref, int index) {
    Widget screen;
    String category;
    switch (index) {
      case 0:
        screen = const DedicatedAcademicsScreen();
        category = 'Academics';
        break;
      case 1:
        screen = const DedicatedChannelsScreen();
        category = 'Communication';
        break;
      case 2:
      default:
        screen = const DedicatedFreelanceScreen();
        category = 'Marketplace';
        break;
    }

    ref.read(workspaceActivityProvider.notifier).recordCategoryEvent(category);

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  void _openAiSheet(BuildContext context, WidgetRef ref) {
    ref.read(workspaceActivityProvider.notifier).recordCategoryEvent('AI');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const MochiCopilotSheet(),
    );
  }

  void _openQuickHubSheet(BuildContext context, WidgetRef ref) {
    final academics = ref.read(academicsServiceProvider);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
          child: Wrap(
            runSpacing: 6,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.cardBorder(ctx),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Create & Sync',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMain(ctx),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.task_alt_rounded),
                title: const Text('Add Personal Task'),
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateTaskDialog(context, academics);
                },
              ),
              ListTile(
                leading: const Icon(Icons.assignment_outlined),
                title: const Text('New Coursework Assignment'),
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateAssignmentDialog(context, academics);
                },
              ),
              ListTile(
                leading: const Icon(Icons.campaign_outlined),
                title: const Text('Post Campus Notice'),
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateNoticeDialog(context, academics);
                },
              ),
              ListTile(
                leading: const Icon(Icons.celebration_outlined),
                title: const Text('Publish Campus Event'),
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateEventDialog(context, academics);
                },
              ),
              ListTile(
                leading: const Icon(Icons.chat_bubble_outline_rounded),
                title: const Text('Open Campus Chat & Calls'),
                onTap: () {
                  Navigator.pop(ctx);
                  _navigateToModule(context, ref, 1);
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_awesome),
                title: const Text('Ask Atlas AI Copilot'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openAiSheet(context, ref);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bottomIndex = ref.watch(bottomNavIndexProvider);
    final user = ref.watch(authControllerProvider).value;
    final isAdmin = user?.role == 'ADMIN';
    final isDesktop = MediaQuery.sizeOf(context).width >= 900;
    final isDark = AppColors.isDark(context);
    final bg = AppColors.bg(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final List<Widget> bottomTabs = [
      _HomeHubView(
        onOpenModule: (idx) => _navigateToModule(context, ref, idx),
        onOpenAi: () => _openAiSheet(context, ref),
        onSelectAdmin: isAdmin
            ? () => ref.read(bottomNavIndexProvider.notifier).state = 2
            : null,
        user: user,
      ),
      if (!isDesktop) const CampusAcademicsScreen(embedded: true),
      if (isAdmin) AdminConsoleView(user: user),
      _ProfileView(user: user),
    ];

    final dockItems = const [
      DockNavItem(
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: 'Home',
      ),
      DockNavItem(
        icon: Icons.school_outlined,
        activeIcon: Icons.school_rounded,
        label: 'University',
      ),
      DockNavItem(
        icon: Icons.chat_bubble_outline_rounded,
        activeIcon: Icons.chat_bubble_rounded,
        label: 'Circle',
      ),
      DockNavItem(
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: 'Profile',
      ),
    ];

    final profileTabIdx = bottomTabs.length - 1;
    final activeDockIndex = bottomIndex == 0
        ? 0
        : (!isDesktop && bottomIndex == 1)
            ? 1
            : bottomIndex == profileTabIdx
                ? 3
                : 0;

    return EdgeSwitcherOverlay(
      enabled: !isDesktop,
      onSelectApp: (idx) => _navigateToModule(context, ref, idx),
      onOpenAi: () => _openAiSheet(context, ref),
      child: Scaffold(
        backgroundColor: bg,
        extendBody: !isDesktop,
        appBar: AppBar(
          title: Row(
            children: [
              const NorthstarLogo(size: 32, mode: NorthstarLogoMode.idle),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Northstar Campus',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: isDesktop ? 18 : 16,
                    color: textMain,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: card,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: Border(bottom: BorderSide(color: border)),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: RepaintBoundary(
                  child: ObsidianMoonToggle(width: isDesktop ? 68 : 62),
                ),
              ),
            ),
            const SizedBox(width: 2),
            if (isDesktop)
              IconButton(
                tooltip:
                    bottomIndex == 0 ? 'Profile & Account' : 'Back to Dashboard',
                icon: Icon(
                  bottomIndex == 0
                      ? Icons.person_outline_rounded
                      : Icons.dashboard_outlined,
                  color: textMuted,
                ),
                onPressed: () {
                  final nextIdx = bottomIndex == 0 ? bottomTabs.length - 1 : 0;
                  ref.read(bottomNavIndexProvider.notifier).state = nextIdx;
                },
              ),
            IconButton(
              tooltip: 'Customize Mochi AI',
              icon: Icon(Icons.tune_rounded, color: textMuted),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MochiSettingsScreen(),
                  ),
                );
              },
            ),
            if (isAdmin)
              IconButton(
                tooltip: 'Admin Console',
                icon: Icon(Icons.admin_panel_settings_outlined, color: textMuted),
                onPressed: () {
                  final adminIdx = isDesktop ? 1 : 2;
                  ref.read(bottomNavIndexProvider.notifier).state = adminIdx;
                },
              ),
            IconButton(
              tooltip: 'Mochi AI Copilot',
              icon: Icon(
                Icons.auto_awesome,
                color: isDark ? const Color(0xFF818CF8) : AppColors.primary,
              ),
              onPressed: () => _openAiSheet(context, ref),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: IndexedStack(
          index: bottomIndex.clamp(0, bottomTabs.length - 1),
          children: bottomTabs,
        ),
        bottomNavigationBar: isDesktop
            ? null
            : FloatingPastelDock(
                items: dockItems,
                currentIndex: activeDockIndex,
                onSelect: (idx) {
                  if (idx == 2) {
                    _navigateToModule(context, ref, 1);
                    return;
                  }
                  final targetTab = idx == 3 ? profileTabIdx : idx;
                  ref.read(bottomNavIndexProvider.notifier).state = targetTab;
                },
                onCenterAction: () => _openQuickHubSheet(context, ref),
              ),
      ),
    );
  }
}

class _HomeHubView extends ConsumerWidget {
  final ValueChanged<int> onOpenModule;
  final VoidCallback onOpenAi;
  final VoidCallback? onSelectAdmin;
  final dynamic user;

  const _HomeHubView({
    required this.onOpenModule,
    required this.onOpenAi,
    this.onSelectAdmin,
    this.user,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return DesktopBentoDashboard(
            user: user,
            onOpenModule: onOpenModule,
            onOpenAi: onOpenAi,
            onSelectAdmin: onSelectAdmin,
          );
        }
        return MobilePastelHome(
          user: user,
          onOpenModule: onOpenModule,
          onOpenAi: onOpenAi,
        );
      },
    );
  }
}

class _ProfileView extends ConsumerWidget {
  final dynamic user;
  const _ProfileView({this.user});

  Future<void> _openEditProfileDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController(text: (user.fullName as String?) ?? '');
    final branchCtrl = TextEditingController(text: (user.branch as String?) ?? 'CSE');
    final semCtrl = TextEditingController(
      text: ((user.semester as int?) ?? 1).toString(),
    );
    final sectionCtrl = TextEditingController(text: (user.section as String?) ?? 'A');
    final rollCtrl = TextEditingController(text: (user.rollNumber as String?) ?? '');
    final cgpaCtrl = TextEditingController(
      text: user.cgpa != null ? user.cgpa.toString() : '',
    );
    final bioCtrl = TextEditingController(text: (user.bio as String?) ?? '');
    bool saving = false;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.card(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Edit Academic Profile',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 8),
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
                        decoration: const InputDecoration(labelText: 'Semester'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: sectionCtrl,
                        decoration: const InputDecoration(labelText: 'Section'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: cgpaCtrl,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'CGPA'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rollCtrl,
                  decoration: const InputDecoration(labelText: 'Roll Number'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: bioCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Bio / Focus'),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!,
                      style:
                          const TextStyle(color: AppColors.error, fontSize: 12)),
                ],
              ],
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
              child: const Text('Save to DB'),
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

    final isDark = AppColors.isDark(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final initials = (user.fullName as String)
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 118),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.pastelPeriwinkle(context),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: border),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.white,
                child: Text(
                  initials.isEmpty ? 'N' : initials,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: textMain,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                user.fullName,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: textMain,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                user.email,
                style: TextStyle(color: textMuted, fontSize: 13),
              ),
              if (user.universityName != null) ...[
                const SizedBox(height: 4),
                Text(
                  user.universityName as String,
                  style: TextStyle(
                    color: textMain,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  Chip(
                    label: Text('${user.role} · ${user.accountType}'),
                    backgroundColor: isDark
                        ? const Color(0xFF1E293B)
                        : Colors.white.withValues(alpha: 0.8),
                    side: BorderSide(color: border),
                  ),
                  if (user.branch != null)
                    Chip(
                      label: Text(
                        '${user.branch}${user.semester != null ? ' · Sem ${user.semester}' : ''}',
                      ),
                      backgroundColor: isDark
                          ? const Color(0xFF1E293B)
                          : Colors.white.withValues(alpha: 0.8),
                      side: BorderSide(color: border),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _openEditProfileDialog(context, ref),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit Academic Profile'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.pastelHighlightInk(context),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          color: card,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: border),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.auto_awesome, color: Color(0xFF7C3AED)),
                title: const Text('Mochi AI & Appearance'),
                subtitle:
                    const Text('Customize fur colors, shaders, lighting & themes'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const MochiSettingsScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          icon: const Icon(Icons.logout),
          label: const Text('Sign Out'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
            side: const BorderSide(color: AppColors.error),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: () => ref.read(authControllerProvider.notifier).logout(),
        ),
      ],
    );
  }
}
