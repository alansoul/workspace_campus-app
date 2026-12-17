// ============================================================================
// desktop_bento_dashboard.dart
// Purpose: Desktop-first SaaS dashboard with a collapsible left sidebar,
//          KPI summary row, live weekly activity pulse chart, searchable
//          module bento grid, interactive AI companion stage, and recent prompts.
// Role in app: Rendered by `DashboardShell` (`_HomeHubView`) on viewports
//              `>= 900px`; watches `mochiConfigProvider`, `workspaceActivityProvider`,
//              and `freelanceServiceProvider` via Riverpod.
// ============================================================================

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import 'package:campus_mobile/core/services/activity_tracker.dart';
import 'package:campus_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:campus_mobile/features/copilot/data/models/mochi_settings.dart';
import 'package:campus_mobile/features/copilot/presentation/widgets/mochi_avatar_widget.dart';
import 'package:campus_mobile/features/freelance/data/services/freelance_service.dart';
import 'package:campus_mobile/features/settings/presentation/screens/mochi_settings_screen.dart';
import 'package:campus_mobile/shared/widgets/northstar_logo.dart';

/// Desktop-width bento workspace dashboard combining a collapsible navigation
/// rail, overview KPIs, weekly activity pulse chart, searchable module cards,
/// and the interactive Mochi/Atlas companion stage.
class DesktopBentoDashboard extends ConsumerStatefulWidget {
  /// Creates a `DesktopBentoDashboard`.
  const DesktopBentoDashboard({
    super.key,
    required this.user,
    required this.onOpenModule,
    required this.onOpenAi,
    this.onSelectAdmin,
  });

  /// Current authenticated user object (used for greeting, campus label, and admin checks).
  final dynamic user;

  /// Callback receiving a module index (`0` Academics, `1` Chat, `2` Freelance).
  final ValueChanged<int> onOpenModule;

  /// Callback that opens the Mochi/Atlas AI copilot sheet.
  final VoidCallback onOpenAi;

  /// Optional callback shown only for admin-capable users to switch to the Admin Console.
  final VoidCallback? onSelectAdmin;

  /// Creates the state managing sidebar collapse, search filtering, and avatar actions.
  @override
  ConsumerState<DesktopBentoDashboard> createState() =>
      _DesktopBentoDashboardState();
}

/// Mutable UI state for `DesktopBentoDashboard`.
class _DesktopBentoDashboardState extends ConsumerState<DesktopBentoDashboard> {
  /// Whether the left sidebar is collapsed (`76px`) instead of expanded (`244px`).
  bool _sidebarCollapsed = false;

  /// Selected sidebar section deciding whether KPIs and the pulse chart are visible.
  String _sidebarSection = 'overview'; // 'overview' | 'directory'

  /// Live search query used to filter module cards in the bento grid.
  String _searchQuery = '';

  /// Selected activity category filter for the weekly pulse bar chart.
  String _pulseCategory = 'All';

  /// Active animation pose played by `MochiAvatarWidget` on the companion stage.
  MochiAction _mochiAction = MochiAction.idle;

  /// Optional Atlas act identifier paired with `_mochiAction` when persona is `'atlas'`.
  String? _atlasActId;

  /// Incrementing counter that tells `MochiAvatarWidget` to trigger `_mochiAction`.
  int _mochiActionTrigger = 0;

  /// Incrementing counter that triggers a boop reaction when tapping the avatar stage.
  int _mochiBoopTrigger = 0;

  /// Returns a greeting based on the user's current local hour.
  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  /// Plays a companion animation action and optional Atlas act on the right-hand stage.
  void _triggerAction(MochiAction action, {String? atlasActId}) {
    setState(() {
      _mochiAction = action;
      _atlasActId = atlasActId;
      _mochiActionTrigger++;
    });
  }

  /// Builds the two-pane desktop layout with a collapsible sidebar and responsive bento canvas.
  @override
  Widget build(BuildContext context) {
    // Resolve theme-aware surface/text colors and watch Riverpod companion & activity state.
    final isDark = AppColors.isDark(context);
    final bg = AppColors.bg(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final mochiConfig = ref.watch(mochiConfigProvider);
    final activity = ref.watch(workspaceActivityProvider);

    // Derive safe display values and check whether admin governance tools should be shown.
    final fullName = (widget.user?.fullName as String?) ?? 'Scholar';
    final firstName = fullName.trim().split(RegExp(r'\s+')).first;
    final universityName =
        (widget.user?.universityName as String?) ?? 'Personal Workspace';
    final roleStr = (widget.user?.role as String?) ?? 'STUDENT';
    final isAdmin = (widget.user?.isAdminCapable == true) ||
        const [
          'ADMIN',
          'CAMPUS_ADMIN',
          'SUPER_ADMIN',
          'FINANCE_OPERATOR',
          'SUPPORT_OPERATOR',
        ].contains(roleStr);
    final activeMode = ref.watch(freelanceServiceProvider).activeWorkspaceMode;

    // Define all desktop workspace launcher cards; Admin Console appears only for admins.
    final modules = <_DesktopModuleItem>[
      _DesktopModuleItem(
        title: 'Atlas AI Copilot',
        tag: 'AI Assistant',
        description:
            '3D Atlas companion with 56+ acts for research, timetable queries & multi-agent workflows.',
        svgAsset: 'assets/icons/mochi.svg',
        tagColor: const Color(0xFF9333EA),
        onTap: () {
          ref.read(workspaceActivityProvider.notifier).recordCategoryEvent('AI');
          widget.onOpenAi();
        },
      ),
      _DesktopModuleItem(
        title: 'Academics & Drive',
        tag: 'University',
        description:
            'Attendance tracker, PYQ notes repository, exams, and timetable sync.',
        svgAsset: 'assets/icons/academics.svg',
        tagColor: const Color(0xFF2563EB),
        onTap: () => widget.onOpenModule(0),
      ),
      _DesktopModuleItem(
        title: 'Campus Chat',
        tag: 'Channels & Calls',
        description:
            'Verified university channels, direct threads, and LiveKit voice/video rooms.',
        svgAsset: 'assets/icons/chat.svg',
        tagColor: const Color(0xFF0284C7),
        onTap: () => widget.onOpenModule(1),
      ),
      _DesktopModuleItem(
        title: 'Freelance Hub',
        tag: 'Escrow Gigs',
        description:
            'Peer bounties, UI/dev sprints, and milestone escrow payouts.',
        svgAsset: 'assets/icons/freelance.svg',
        tagColor: const Color(0xFF059669),
        onTap: () => widget.onOpenModule(2),
      ),
      _DesktopModuleItem(
        title: 'Workspace & AI Studio',
        tag: 'Personalize',
        description:
            'Customize Atlas 3D avatar, accessories, Mochi fur shaders & dark/light theme.',
        svgAsset: 'assets/icons/settings.svg',
        tagColor: const Color(0xFF475569),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const MochiSettingsScreen()),
          );
        },
      ),
      if (isAdmin && widget.onSelectAdmin != null)
        _DesktopModuleItem(
          title: 'Admin Console',
          tag: 'Governance',
          description:
              'University member directory, domain allowlists & notices.',
          svgAsset: 'assets/icons/admin-shield.svg',
          tagColor: const Color(0xFFEA580C),
          onTap: widget.onSelectAdmin!,
        ),
    ];

    // Filter module cards live against the top search field query.
    final q = _searchQuery.trim().toLowerCase();
    final filteredModules = q.isEmpty
        ? modules
        : modules
            .where((m) =>
                m.title.toLowerCase().contains(q) ||
                m.tag.toLowerCase().contains(q) ||
                m.description.toLowerCase().contains(q))
            .toList();

    // Compute per-weekday event totals for the active activity pulse category filter.
    final weeklyCounts = WorkspaceActivityNotifier.weekDays.map((day) {
      final bucket = activity.weeklyBuckets[day];
      if (bucket == null) return 0;
      if (_pulseCategory == 'All') {
        return bucket.values.fold<int>(0, (sum, v) => sum + v);
      }
      return bucket[_pulseCategory] ?? 0;
    }).toList();

    // Sum total weekly events for the KPI card and clamp maxBar >= 1 to avoid divide-by-zero.
    final totalTrackedEvents = activity.weeklyBuckets.values.fold<int>(
      0,
      (sum, m) => sum + m.values.fold<int>(0, (s, v) => s + v),
    );
    final maxBar = math.max(1, weeklyCounts.fold<int>(0, math.max));

    return ColoredBox(
      color: bg,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Collapsible Left SaaS Sidebar
          // Smoothly animates between icon-only rail (76px) and full navigation sidebar (244px).
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: _sidebarCollapsed ? 76 : 244,
            decoration: BoxDecoration(
              color: card,
              border: Border(right: BorderSide(color: border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: _sidebarCollapsed
                            ? Alignment.center
                            : Alignment.centerRight,
                        child: IconButton(
                          tooltip: _sidebarCollapsed
                              ? 'Expand sidebar'
                              : 'Collapse sidebar',
                          icon: Icon(
                            _sidebarCollapsed
                                ? Icons.keyboard_double_arrow_right_rounded
                                : Icons.keyboard_double_arrow_left_rounded,
                            size: 18,
                            color: textMuted,
                          ),
                          onPressed: () => setState(
                              () => _sidebarCollapsed = !_sidebarCollapsed),
                        ),
                      ),
                      const SizedBox(height: 4),
                      _SidebarNavPill(
                        collapsed: _sidebarCollapsed,
                        selected: _sidebarSection == 'overview',
                        icon: Icons.explore_rounded,
                        label: 'Overview',
                        badge: 'Live',
                        isDark: isDark,
                        onTap: () =>
                            setState(() => _sidebarSection = 'overview'),
                      ),
                      const SizedBox(height: 6),
                      _SidebarNavPill(
                        collapsed: _sidebarCollapsed,
                        selected: _sidebarSection == 'directory',
                        icon: Icons.grid_view_rounded,
                        label: 'App Directory',
                        isDark: isDark,
                        onTap: () =>
                            setState(() => _sidebarSection = 'directory'),
                      ),
                    ],
                  ),
                ),
                if (!_sidebarCollapsed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 16, 6),
                    child: Text(
                      'QUICK JUMP',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: textMuted,
                      ),
                    ),
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      _QuickJumpTile(
                        collapsed: _sidebarCollapsed,
                        svgAsset: 'assets/icons/mochi.svg',
                        label: 'Atlas AI Copilot',
                        textMain: textMain,
                        textMuted: textMuted,
                        onTap: widget.onOpenAi,
                      ),
                      _QuickJumpTile(
                        collapsed: _sidebarCollapsed,
                        svgAsset: 'assets/icons/academics.svg',
                        label: 'Academics & Drive',
                        textMain: textMain,
                        textMuted: textMuted,
                        onTap: () => widget.onOpenModule(0),
                      ),
                      _QuickJumpTile(
                        collapsed: _sidebarCollapsed,
                        svgAsset: 'assets/icons/chat.svg',
                        label: 'Campus Chat',
                        textMain: textMain,
                        textMuted: textMuted,
                        onTap: () => widget.onOpenModule(1),
                      ),
                      _QuickJumpTile(
                        collapsed: _sidebarCollapsed,
                        svgAsset: 'assets/icons/freelance.svg',
                        label: 'Freelance Hub',
                        textMain: textMain,
                        textMuted: textMuted,
                        onTap: () => widget.onOpenModule(2),
                      ),
                      _QuickJumpTile(
                        collapsed: _sidebarCollapsed,
                        svgAsset: 'assets/icons/settings.svg',
                        label: 'Settings & Studio',
                        textMain: textMain,
                        textMuted: textMuted,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const MochiSettingsScreen()),
                          );
                        },
                      ),
                      // Workspace mode switcher persists mode across Freelance and Auth controllers (or jumps to Admin Console).
                      if (!_sidebarCollapsed) ...[
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.only(left: 10, bottom: 8),
                          child: Text(
                            'WORKSPACE MODE',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                              color: textMuted,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E293B).withValues(alpha: 0.6)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border),
                          ),
                          child: GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisSpacing: 4,
                            mainAxisSpacing: 4,
                            childAspectRatio: 2.6,
                            children: [
                              for (final m in [
                                ('FREELANCER', 'Freelancer'),
                                ('CLIENT', 'Client'),
                                ('AGENCY', 'Agency'),
                                if (isAdmin) ('ADMIN', 'Admin'),
                              ])
                                InkWell(
                                  borderRadius: BorderRadius.circular(9),
                                  onTap: () async {
                                    if (m.$1 == 'ADMIN' &&
                                        widget.onSelectAdmin != null) {
                                      await ref
                                          .read(authControllerProvider.notifier)
                                          .switchWorkspaceMode('ADMIN');
                                      widget.onSelectAdmin!();
                                      return;
                                    }
                                    await ref
                                        .read(freelanceServiceProvider)
                                        .switchWorkspaceMode(m.$1);
                                    await ref
                                        .read(authControllerProvider.notifier)
                                        .switchWorkspaceMode(m.$1);
                                    widget.onOpenModule(2);
                                  },
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: activeMode == m.$1
                                          ? card
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9),
                                      border: activeMode == m.$1
                                          ? Border.all(color: border)
                                          : null,
                                    ),
                                    child: Text(
                                      m.$2,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: activeMode == m.$1
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: activeMode == m.$1
                                            ? textMain
                                            : textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Sidebar footer displaying domain-isolated campus status when expanded.
                if (!_sidebarCollapsed)
                  Container(
                    margin: const EdgeInsets.all(14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1E293B).withValues(alpha: 0.7)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      children: [
                        const NorthstarLogo(
                            size: 28, mode: NorthstarLogoMode.idle),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                universityName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: textMain,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Domain-isolated access',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // Main Bento Canvas
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 22, 28, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Greeting + Search + Ask Mochi AI CTA
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    runSpacing: 14,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            universityName.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: isDark
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF0B57D0),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_greetingText()}, $firstName',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.7,
                              color: textMain,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 220,
                            height: 40,
                            child: TextField(
                              onChanged: (v) => setState(() => _searchQuery = v),
                              style: TextStyle(fontSize: 13, color: textMain),
                              decoration: InputDecoration(
                                hintText: 'Filter modules...',
                                hintStyle:
                                    TextStyle(fontSize: 12.5, color: textMuted),
                                prefixIcon: Icon(Icons.search_rounded,
                                    size: 18, color: textMuted),
                                filled: true,
                                fillColor: card,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 0),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: border),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: border),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.icon(
                            onPressed: widget.onOpenAi,
                            icon: const Icon(Icons.auto_awesome, size: 16),
                            label: const Text('Ask Atlas AI'),
                            style: FilledButton.styleFrom(
                              backgroundColor: isDark
                                  ? const Color(0xFF6366F1)
                                  : const Color(0xFF0F172A),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 4-Column KPI Row
                  // Shown only in 'overview' mode; 'directory' focuses straight on module cards.
                  if (_sidebarSection == 'overview') ...[
                    Row(
                      children: [
                        Expanded(
                          child: _DesktopKpiCard(
                            label: 'Campus Status',
                            value: widget.user?.universityName != null
                                ? 'Verified Student'
                                : 'Individual',
                            subline: universityName,
                            icon: Icons.badge_outlined,
                            accent: const Color(0xFF2563EB),
                            card: card,
                            border: border,
                            textMain: textMain,
                            textMuted: textMuted,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _DesktopKpiCard(
                            label: mochiConfig.persona == 'mochi'
                                ? 'Mochi AI Coat'
                                : 'Atlas AI Style',
                            value: mochiConfig.persona == 'mochi'
                                ? mochiConfig.presetName
                                : mochiConfig.atlasPresetName,
                            subline: 'Customize AI & shaders ->',
                            icon: Icons.palette_outlined,
                            accent: const Color(0xFF7C3AED),
                            card: card,
                            border: border,
                            textMain: textMain,
                            textMuted: textMuted,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const MochiSettingsScreen()),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _DesktopKpiCard(
                            label: 'Tracked Prompts',
                            value: '${activity.questions.length} Asked',
                            subline: '$totalTrackedEvents weekly actions logged',
                            icon: Icons.history_edu_rounded,
                            accent: const Color(0xFF059669),
                            card: card,
                            border: border,
                            textMain: textMain,
                            textMuted: textMuted,
                            onTap: widget.onOpenAi,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _DesktopKpiCard(
                            label: 'Workspace Modules',
                            value: '${modules.length} Active Apps',
                            subline: 'Explore Freelance Escrow ->',
                            icon: Icons.trending_up_rounded,
                            accent: const Color(0xFF0891B2),
                            card: card,
                            border: border,
                            textMain: textMain,
                            textMuted: textMuted,
                            onTap: () => widget.onOpenModule(2),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],

                  // 12-Column Responsive Bento Layout
                  LayoutBuilder(
                    builder: (context, constraints) {
                      // Side-by-side 8:4 split when >= 1060px wide; otherwise stack vertically.
                      final wideRightRail = constraints.maxWidth >= 1060;
                      final leftColumn = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_sidebarSection == 'overview') ...[
                            // Live Workspace Activity Pulse Card
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: card,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    runSpacing: 10,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Workspace Activity Pulse',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: textMain,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Live tracked usage across AI, Academics, Marketplace & Chat',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Wrap(
                                        spacing: 6,
                                        children: [
                                          'All',
                                          'AI',
                                          'Academics',
                                          'Marketplace',
                                          'Communication',
                                        ].map((cat) {
                                          final active = _pulseCategory == cat;
                                          return InkWell(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            onTap: () => setState(
                                                () => _pulseCategory = cat),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 11,
                                                      vertical: 6),
                                              decoration: BoxDecoration(
                                                color: active
                                                    ? (isDark
                                                        ? const Color(0xFF6366F1)
                                                        : const Color(0xFF0F172A))
                                                    : (isDark
                                                        ? const Color(0xFF1E293B)
                                                        : const Color(0xFFF1F5F9)),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                cat,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: active
                                                      ? Colors.white
                                                      : textMuted,
                                                ),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                  SizedBox(
                                    height: 130,
                                    child: RepaintBoundary(
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: List.generate(7, (i) {
                                          final count = weeklyCounts[i];
                                          // Keep empty days visible (0.08) and non-zero days legible (>= 0.14).
                                          final ratio = count == 0
                                              ? 0.08
                                              : (count / maxBar)
                                                  .clamp(0.14, 1.0);
                                          // Respect reduced-motion accessibility setting for bar height transitions.
                                          final reduceMotion =
                                              MediaQuery.maybeOf(context)
                                                      ?.disableAnimations ??
                                                  false;
                                          return Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              Text(
                                                '$count',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: textMuted,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Container(
                                                width: 24,
                                                height: 82,
                                                alignment:
                                                    Alignment.bottomCenter,
                                                decoration: BoxDecoration(
                                                  color: isDark
                                                      ? const Color(0xFF1E293B)
                                                      : const Color(0xFFF1F5F9),
                                                  borderRadius:
                                                      BorderRadius.circular(99),
                                                ),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(99),
                                                  child:
                                                      TweenAnimationBuilder<
                                                          double>(
                                                    tween: Tween<double>(
                                                      begin: ratio,
                                                      end: ratio,
                                                    ),
                                                    duration: reduceMotion
                                                        ? Duration.zero
                                                        : const Duration(
                                                            milliseconds: 260),
                                                    curve: Curves.easeOutCubic,
                                                    builder: (_, scaleY, _) =>
                                                        Transform.scale(
                                                      scaleY: scaleY,
                                                      alignment: Alignment
                                                          .bottomCenter,
                                                      child: const SizedBox(
                                                        width: 24,
                                                        height: 82,
                                                        child: DecoratedBox(
                                                          decoration:
                                                              BoxDecoration(
                                                            gradient:
                                                                LinearGradient(
                                                              begin: Alignment
                                                                  .topCenter,
                                                              end: Alignment
                                                                  .bottomCenter,
                                                              colors: [
                                                                Color(
                                                                    0xFF8B5CF6),
                                                                Color(
                                                                    0xFF4F46E5),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                WorkspaceActivityNotifier
                                                    .weekDays[i],
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: textMuted,
                                                ),
                                              ),
                                            ],
                                          );
                                        }),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],

                          // 2-Column Bento App Grid
                          // Drops from 2 columns to 1 column when the left pane narrows below 560px.
                          LayoutBuilder(
                            builder: (ctx, box) {
                              final crossAxisCount =
                                  box.maxWidth >= 560 ? 2 : 1;
                              return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: filteredModules.length,
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                  mainAxisExtent: 176,
                                ),
                                itemBuilder: (_, i) => _DesktopModuleCard(
                                  item: filteredModules[i],
                                  card: card,
                                  border: border,
                                  textMain: textMain,
                                  textMuted: textMuted,
                                  isDark: isDark,
                                ),
                              );
                            },
                          ),
                        ],
                      );

                      final rightColumn = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Seamless Large Mochi Companion Stage (zero inner rectangle border)
                          Container(
                            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                            decoration: BoxDecoration(
                              color: card,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: border),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            mochiConfig.persona == 'mochi'
                                                ? 'Mochi Companion'
                                                : 'Atlas AI Companion',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: textMain,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            mochiConfig.persona == 'mochi'
                                                ? 'Tap Mochi to boop · ${mochiConfig.presetName}'
                                                : '56+ Acts · ${mochiConfig.atlasPresetName}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Customize Mochi',
                                      icon: Icon(Icons.tune_rounded,
                                          size: 19, color: textMuted),
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const MochiSettingsScreen(),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                // Interactive avatar stage: tapping increments `_mochiBoopTrigger` for a boop reaction.
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _mochiBoopTrigger++),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(20),
                                      gradient: RadialGradient(
                                        center: Alignment.center,
                                        radius: 0.9,
                                        colors: [
                                          Color(mochiConfig.atlasGlowColor)
                                              .withValues(alpha: isDark ? 0.16 : 0.12),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                    child: Center(
                                      child: RepaintBoundary(
                                        child: MochiAvatarWidget(
                                          size: 196,
                                          mood: MochiMood.happy,
                                          boopTrigger: _mochiBoopTrigger,
                                          action: _mochiAction,
                                          atlasActId: _atlasActId,
                                          actionTrigger: _mochiActionTrigger,
                                          showActPill: false,
                                          allowWeb3D: false,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                // Persona-specific action chips (Mochi fur gestures vs Atlas 56+ acts).
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  alignment: WrapAlignment.center,
                                  children: mochiConfig.persona == 'mochi'
                                      ? [
                                          _ActionChip(
                                            label: 'Wave',
                                            onTap: () => _triggerAction(
                                                MochiAction.waveTentacles),
                                            isDark: isDark,
                                            border: border,
                                            textMain: textMain,
                                          ),
                                          _ActionChip(
                                            label: 'Swim',
                                            onTap: () => _triggerAction(
                                                MochiAction.swimPulse),
                                            isDark: isDark,
                                            border: border,
                                            textMain: textMain,
                                          ),
                                          _ActionChip(
                                            label: 'Twirl',
                                            onTap: () => _triggerAction(
                                                MochiAction.celebrateTwirl),
                                            isDark: isDark,
                                            border: border,
                                            textMain: textMain,
                                          ),
                                          _ActionChip(
                                            label: 'Hop',
                                            onTap: () => _triggerAction(
                                                MochiAction.excitedHop),
                                            isDark: isDark,
                                            border: border,
                                            textMain: textMain,
                                          ),
                                        ]
                                      : [
                                          _ActionChip(
                                            label: '👋 Wave',
                                            onTap: () => _triggerAction(
                                              MochiAction.waveTentacles,
                                              atlasActId: 'wave_bounce',
                                            ),
                                            isDark: isDark,
                                            border: border,
                                            textMain: textMain,
                                          ),
                                          _ActionChip(
                                            label: '🌪️ Spin',
                                            onTap: () => _triggerAction(
                                              MochiAction.celebrateTwirl,
                                              atlasActId: 'rainbow_aura_twirl',
                                            ),
                                            isDark: isDark,
                                            border: border,
                                            textMain: textMain,
                                          ),
                                          _ActionChip(
                                            label: '💖 Love',
                                            onTap: () => _triggerAction(
                                              MochiAction.boop,
                                              atlasActId: 'love_struck_float',
                                            ),
                                            isDark: isDark,
                                            border: border,
                                            textMain: textMain,
                                          ),
                                          _ActionChip(
                                            label: '🤸 Backflip',
                                            onTap: () => _triggerAction(
                                              MochiAction.excitedHop,
                                              atlasActId: 'backflip_360',
                                            ),
                                            isDark: isDark,
                                            border: border,
                                            textMain: textMain,
                                          ),
                                        ],
                                ),
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: widget.onOpenAi,
                                    icon: const Icon(Icons.auto_awesome,
                                        size: 16),
                                    label: Text(
                                      mochiConfig.persona == 'mochi'
                                          ? 'Open Mochi AI Copilot'
                                          : 'Open Atlas AI Copilot',
                                    ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: isDark
                                          ? const Color(0xFF6366F1)
                                          : const Color(0xFF0F172A),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Tracked Questions Card
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: card,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Tracked Questions',
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: textMain,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: widget.onOpenAi,
                                      child: const Text('Ask AI'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                // Show onboarding hint when empty, or up to the 4 most recent tracked prompts.
                                if (activity.questions.isEmpty)
                                  Text(
                                    'No prompts asked yet. Ask Mochi about exams, timetables, or bounties and your history will track here automatically.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.45,
                                      color: textMuted,
                                    ),
                                  )
                                else
                                  ...activity.questions.take(4).map(
                                        (qItem) => InkWell(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          onTap: widget.onOpenAi,
                                          child: Container(
                                            margin: const EdgeInsets.only(
                                                bottom: 8),
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? const Color(0xFF1E293B)
                                                  : const Color(0xFFF8FAFC),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(color: border),
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    qItem.question,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: textMain,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                            0xFF6366F1)
                                                        .withValues(
                                                            alpha: 0.14),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                  ),
                                                  child: Text(
                                                    qItem.category,
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: isDark
                                                          ? const Color(
                                                              0xFFA5B4FC)
                                                          : const Color(
                                                              0xFF4F46E5),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                              ],
                            ),
                          ),
                        ],
                      );

                      // Stack columns vertically on narrower desktop panes (< 1060px).
                      if (!wideRightRail) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            leftColumn,
                            const SizedBox(height: 18),
                            rightColumn,
                          ],
                        );
                      }

                      // Use an 8:4 horizontal bento ratio on wide desktop viewports (>= 1060px).
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 8, child: leftColumn),
                          const SizedBox(width: 20),
                          Expanded(flex: 4, child: rightColumn),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Selectable navigation pill button used in the desktop sidebar.
class _SidebarNavPill extends StatelessWidget {
  /// Creates a `_SidebarNavPill`.
  const _SidebarNavPill({
    required this.collapsed,
    required this.selected,
    required this.icon,
    required this.label,
    this.badge,
    required this.isDark,
    required this.onTap,
  });

  /// Whether the parent sidebar is currently collapsed to icon-only width.
  final bool collapsed;

  /// Whether this navigation section is currently active.
  final bool selected;

  /// Leading icon shown in both collapsed and expanded modes.
  final IconData icon;

  /// Section title displayed when the sidebar is expanded.
  final String label;

  /// Optional pill tag shown on the trailing edge when expanded.
  final String? badge;

  /// Whether dark theme styling is active.
  final bool isDark;

  /// Callback invoked when the pill is tapped.
  final VoidCallback onTap;

  /// Builds the pill container, centering the icon when collapsed or showing label and badge when expanded.
  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? (isDark ? const Color(0xFF6366F1) : const Color(0xFF0F172A))
        : Colors.transparent;
    final fg = selected
        ? Colors.white
        : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569));

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: collapsed ? 0 : 12,
          vertical: 11,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment:
              collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: fg),
            if (!collapsed) ...[
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact quick-launch row in the desktop sidebar with an SVG icon and tooltip.
class _QuickJumpTile extends StatelessWidget {
  /// Creates a `_QuickJumpTile`.
  const _QuickJumpTile({
    required this.collapsed,
    required this.svgAsset,
    required this.label,
    required this.textMain,
    required this.textMuted,
    required this.onTap,
  });

  /// Whether the parent sidebar is collapsed (hides text label and centers the icon).
  final bool collapsed;

  /// Path to the SVG module icon asset.
  final String svgAsset;

  /// Tooltip and expanded row label.
  final String label;

  /// Primary text color for the row label.
  final Color textMain;

  /// Muted color for the trailing launch arrow icon.
  final Color textMuted;

  /// Callback invoked when the tile is tapped.
  final VoidCallback onTap;

  /// Builds the tooltip-wrapped quick-jump row.
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            mainAxisAlignment:
                collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SvgPicture.asset(
                  svgAsset,
                  width: 24,
                  height: 24,
                  fit: BoxFit.contain,
                ),
              ),
              if (!collapsed) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textMain,
                    ),
                  ),
                ),
                Icon(Icons.north_east_rounded, size: 13, color: textMuted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Summary KPI metric card rendered in the 4-column desktop overview strip.
class _DesktopKpiCard extends StatelessWidget {
  /// Creates a `_DesktopKpiCard`.
  const _DesktopKpiCard({
    required this.label,
    required this.value,
    required this.subline,
    required this.icon,
    required this.accent,
    required this.card,
    required this.border,
    required this.textMain,
    required this.textMuted,
    this.onTap,
  });

  /// Upper KPI metric label.
  final String label;

  /// Prominent primary KPI value.
  final String value;

  /// Secondary helper caption or call-to-action line.
  final String subline;

  /// Icon displayed inside the tinted top-right badge.
  final IconData icon;

  /// Accent color for the icon badge and interactive subline text.
  final Color accent;

  /// Card background surface color.
  final Color card;

  /// Card border color.
  final Color border;

  /// Primary text color.
  final Color textMain;

  /// Secondary text color.
  final Color textMuted;

  /// Optional tap callback (highlights `subline` with `accent` when non-null).
  final VoidCallback? onTap;

  /// Builds the clickable KPI card with label, icon badge, value, and subline.
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textMuted,
                    ),
                  ),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 16, color: accent),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: textMain,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subline,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: onTap != null ? accent : textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Immutable view-model describing a module launcher card in `DesktopBentoDashboard`.
class _DesktopModuleItem {
  /// Creates a `_DesktopModuleItem`.
  const _DesktopModuleItem({
    required this.title,
    required this.tag,
    required this.description,
    required this.svgAsset,
    required this.tagColor,
    required this.onTap,
  });

  /// Module card title.
  final String title;

  /// Short category tag shown in the top-right pill.
  final String tag;

  /// Two-line summary displayed on the card body.
  final String description;

  /// Path to the SVG icon asset for the module.
  final String svgAsset;

  /// Accent tint used for the tag pill and hover border highlight.
  final Color tagColor;

  /// Navigation/launch callback when the card is clicked.
  final VoidCallback onTap;
}

/// Interactive bento grid card with hover border highlight and reduced-motion scale feedback.
class _DesktopModuleCard extends StatefulWidget {
  /// Creates a `_DesktopModuleCard`.
  const _DesktopModuleCard({
    required this.item,
    required this.card,
    required this.border,
    required this.textMain,
    required this.textMuted,
    required this.isDark,
  });

  /// Module metadata and tap callback rendered by this card.
  final _DesktopModuleItem item;

  /// Surface background color.
  final Color card;

  /// Default border color when not hovered.
  final Color border;

  /// Primary title text color.
  final Color textMain;

  /// Muted description text color.
  final Color textMuted;

  /// Whether dark theme colors are active.
  final bool isDark;

  /// Creates the state tracking pointer hover and press feedback.
  @override
  State<_DesktopModuleCard> createState() => _DesktopModuleCardState();
}

/// Tracks hover and press states for `_DesktopModuleCard`.
class _DesktopModuleCardState extends State<_DesktopModuleCard> {
  bool _hovered = false;
  bool _pressed = false;

  /// Builds the hover-animated bento card while honoring `disableAnimations`.
  @override
  Widget build(BuildContext context) {
    // Disable scale transitions when reduced motion is enabled in platform accessibility settings.
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final scale = reduceMotion
        ? 1.0
        : (_pressed ? 0.98 : (_hovered ? 1.012 : 1.0));
    final activeBorder = _hovered
        ? widget.item.tagColor.withValues(alpha: widget.isDark ? 0.5 : 0.35)
        : widget.border;

    return RepaintBoundary(
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: AnimatedScale(
          scale: scale,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              onTap: widget.item.onTap,
              onTapDown: (_) => setState(() => _pressed = true),
              onTapCancel: () => setState(() => _pressed = false),
              onTapUp: (_) => setState(() => _pressed = false),
              borderRadius: BorderRadius.circular(22),
              child: Ink(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: widget.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: activeBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SvgPicture.asset(
                            widget.item.svgAsset,
                            width: 40,
                            height: 40,
                            fit: BoxFit.contain,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: widget.item.tagColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            widget.item.tag,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: widget.isDark
                                  ? Colors.white
                                  : widget.item.tagColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: widget.textMain,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        widget.item.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: widget.textMuted,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Open workspace',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: widget.isDark
                                ? const Color(0xFF93C5FD)
                                : const Color(0xFF1D4ED8),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: widget.isDark
                              ? const Color(0xFF93C5FD)
                              : const Color(0xFF1D4ED8),
                        ),
                      ],
                    ),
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

/// Compact pill button used beneath the desktop AI companion stage to trigger avatar acts.
class _ActionChip extends StatelessWidget {
  /// Creates an `_ActionChip`.
  const _ActionChip({
    required this.label,
    required this.onTap,
    required this.isDark,
    required this.border,
    required this.textMain,
  });

  /// Display text shown inside the pill chip.
  final String label;

  /// Callback invoked when the chip is tapped.
  final VoidCallback onTap;

  /// Whether dark mode background tint is active.
  final bool isDark;

  /// Border color for the chip outline.
  final Color border;

  /// Foreground text color.
  final Color textMain;

  /// Builds the pill-shaped interactive action chip.
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF1E293B).withValues(alpha: 0.75)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: textMain,
          ),
        ),
      ),
    );
  }
}
