import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import 'package:campus_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:campus_mobile/features/copilot/data/models/mochi_settings.dart';
import 'package:campus_mobile/features/copilot/presentation/screens/mochi_copilot_sheet.dart';
import 'package:campus_mobile/features/copilot/presentation/widgets/mochi_avatar_widget.dart';
import 'package:campus_mobile/features/settings/presentation/screens/mochi_settings_screen.dart';
import 'package:campus_mobile/shared/widgets/northstar_logo.dart';
import '../widgets/capsule_card.dart';
import '../widgets/edge_switcher_overlay.dart';
import 'module_screens.dart';

final bottomNavIndexProvider = StateProvider<int>((ref) => 0);

class DashboardShell extends ConsumerWidget {
  const DashboardShell({super.key});

  void _navigateToModule(BuildContext context, int index) {
    Widget screen;
    switch (index) {
      case 0:
        screen = const DedicatedAcademicsScreen();
        break;
      case 1:
        screen = const DedicatedChannelsScreen();
        break;
      case 2:
      default:
        screen = const DedicatedFreelanceScreen();
        break;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  void _openAiSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const MochiCopilotSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bottomIndex = ref.watch(bottomNavIndexProvider);
    final user = ref.watch(authControllerProvider).value;
    final isAdmin = user?.role == 'ADMIN';

    final List<Widget> bottomTabs = [
      _HomeHubView(
        onOpenModule: (idx) => _navigateToModule(context, idx),
        onOpenAi: () => _openAiSheet(context),
        user: user,
      ),
      if (isAdmin) _AdminConsoleView(user: user),
      _ProfileView(user: user),
    ];

    return EdgeSwitcherOverlay(
      onSelectApp: (idx) => _navigateToModule(context, idx),
      onOpenAi: () => _openAiSheet(context),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        appBar: AppBar(
          title: const Row(
            children: [
              NorthstarLogo(size: 36, mode: NorthstarLogoMode.signature),
              SizedBox(width: 12),
              Text(
                'Northstar Campus',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.surface,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'Customize Mochi AI',
              icon: const Icon(Icons.tune_rounded, color: AppColors.textSecondary),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MochiSettingsScreen(),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Mochi AI Copilot',
              icon: const Icon(Icons.auto_awesome, color: AppColors.primary),
              onPressed: () => _openAiSheet(context),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: IndexedStack(
          index: bottomIndex.clamp(0, bottomTabs.length - 1),
          children: bottomTabs,
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: bottomIndex.clamp(0, bottomTabs.length - 1),
          onDestinationSelected: (idx) =>
              ref.read(bottomNavIndexProvider.notifier).state = idx,
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.primaryContainer,
          elevation: 2,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.grid_view_rounded),
              label: 'Workspace',
            ),
            if (isAdmin)
              const NavigationDestination(
                icon: Icon(Icons.admin_panel_settings_outlined),
                selectedIcon: Icon(Icons.admin_panel_settings, color: AppColors.primary),
                label: 'Admin',
              ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: AppColors.primary),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeHubView extends ConsumerStatefulWidget {
  final Function(int) onOpenModule;
  final VoidCallback onOpenAi;
  final dynamic user;

  const _HomeHubView({
    required this.onOpenModule,
    required this.onOpenAi,
    this.user,
  });

  @override
  ConsumerState<_HomeHubView> createState() => _HomeHubViewState();
}

class _HomeHubViewState extends ConsumerState<_HomeHubView> {
  String _selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final mochiConfig = ref.watch(mochiConfigProvider);
    final fullName = (widget.user?.fullName as String?) ?? 'Scholar';
    final firstName = fullName.trim().split(RegExp(r'\s+')).first;
    final universityName =
        (widget.user?.universityName as String?) ?? 'Personal Workspace';

    final cards = [
      (
        filter: 'University',
        widget: CapsuleCard(
          badgeText: 'ACADEMICS & DRIVE',
          title: 'Campus Academics',
          subtitle: 'Timetable · PYQ notes · Notices & Attendance',
          icon: Icons.school_rounded,
          iconColor: const Color(0xFF1D4ED8),
          iconBackgroundColor: const Color(0xFFDBEAFE),
          gradientColors: const [Color(0xFFEFF6FF), Color(0xFFE0E7FF)],
          svgAssetPath: 'assets/icons/academics.svg',
          onTap: () => widget.onOpenModule(0),
        ),
      ),
      (
        filter: 'Social',
        widget: CapsuleCard(
          badgeText: 'CHANNELS & VOICE',
          title: 'Channels & Spaces',
          subtitle: 'Discord threads · Direct chats · Voice rooms',
          icon: Icons.forum_rounded,
          iconColor: const Color(0xFF7C3AED),
          iconBackgroundColor: const Color(0xFFEDE9FE),
          gradientColors: const [Color(0xFFF3E8FF), Color(0xFFFFEDD5)],
          svgAssetPath: 'assets/icons/chat.svg',
          onTap: () => widget.onOpenModule(1),
        ),
      ),
      (
        filter: 'Work',
        widget: CapsuleCard(
          badgeText: 'FREELANCE & ESCROW',
          title: 'Freelance Hub',
          subtitle: 'Student bounties · Milestone escrow contracts',
          icon: Icons.work_rounded,
          iconColor: const Color(0xFF059669),
          iconBackgroundColor: const Color(0xFFD1FAE5),
          gradientColors: const [Color(0xFFECFDF5), Color(0xFFFEF3C7)],
          svgAssetPath: 'assets/icons/freelance.svg',
          onTap: () => widget.onOpenModule(2),
        ),
      ),
    ];

    final filtered = cards
        .where((c) => _selectedFilter == 'All' || c.filter == _selectedFilter)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 100),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    universityName.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: Color(0xFF0B57D0),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hello, $firstName',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.6,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.border),
              ),
              child: const Text(
                '4 Modules',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Interactive Mochi Companion Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFF3E8FF), Color(0xFFFFFFFF), Color(0xFFFFF1F2)],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              MochiAvatarWidget(
                size: 88,
                mood: MochiMood.happy,
                allowWeb3D: false,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mochi AI · ${mochiConfig.presetName}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Ask about schedules, notes or customize your companion.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        FilledButton(
                          onPressed: widget.onOpenAi,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Ask Mochi', style: TextStyle(fontSize: 11)),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const MochiSettingsScreen(),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Coat', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Quick Bento KPI Strip
        Row(
          children: [
            Expanded(
              child: _BentoMetricTile(
                label: 'Account Tier',
                value: widget.user?.universityName != null ? 'Verified' : 'Individual',
                icon: Icons.verified_user_rounded,
                color: const Color(0xFF0B57D0),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _BentoMetricTile(
                label: 'Active Coat',
                value: mochiConfig.presetName,
                icon: Icons.palette_rounded,
                color: const Color(0xFF7C3AED),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['All', 'University', 'Social', 'Work'].map((label) {
              final selected = _selectedFilter == label;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedFilter = label),
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 14),

        ...filtered.map((item) => item.widget),
      ],
    );
  }
}

class _BentoMetricTile extends StatelessWidget {
  const _BentoMetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminConsoleView extends StatelessWidget {
  final dynamic user;
  const _AdminConsoleView({this.user});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        Text(
          'Institutional Administration',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: Icon(Icons.domain_verification, color: AppColors.primary),
            title: Text('Domain Verification'),
            subtitle: Text('Manage institutional email suffixes and whitelist rules'),
          ),
        ),
      ],
    );
  }
}

class _ProfileView extends ConsumerWidget {
  final dynamic user;
  const _ProfileView({this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (user == null) return const SizedBox.shrink();

    final initials = (user.fullName as String)
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: AppColors.primaryContainer,
                child: Text(
                  initials.isEmpty ? 'N' : initials,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                user.fullName,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                user.email,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Chip(
                label: Text('${user.role} · ${user.accountType}'),
                backgroundColor: const Color(0xFFF1F5F9),
                side: const BorderSide(color: AppColors.border),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.border),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.auto_awesome, color: Color(0xFF7C3AED)),
                title: const Text('Mochi AI & Appearance'),
                subtitle: const Text('Customize fur colors, shaders, lighting & scenes'),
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
