// ============================================================================
// mobile_pastel_home.dart
// Purpose: Renders the mobile-first pastel bento home dashboard with academic
//   progress, AI companion banner, weekly activity chart, and module cards.
// Role in app: Displayed as the primary mobile home view in the dashboard
//   shell, watching Riverpod providers (`academicsServiceProvider`,
//   `mochiConfigProvider`, `workspaceActivityProvider`, `freelanceServiceProvider`)
//   and routing users into Campus Academics, Channels, Freelance Hub, or AI.
// ============================================================================

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import 'package:campus_mobile/core/services/activity_tracker.dart';
import 'package:campus_mobile/features/academics/data/models/academics_models.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/academics/presentation/screens/campus_academics_screen.dart';
import 'package:campus_mobile/features/admin/data/services/admin_service.dart';
import 'package:campus_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:campus_mobile/features/copilot/data/models/mochi_settings.dart';
import 'package:campus_mobile/features/copilot/presentation/widgets/mochi_avatar_widget.dart';
import 'package:campus_mobile/features/freelance/data/services/freelance_service.dart';
import 'package:campus_mobile/features/settings/presentation/screens/mochi_settings_screen.dart';
import 'package:campus_mobile/shared/widgets/pastel_bento_widgets.dart';
import '../widgets/capsule_card.dart';

/// Mobile home screen styled with pastel bento cards, a weekly activity chart,
/// workspace role switcher pills, and quick-launch module capsules.
class MobilePastelHome extends ConsumerStatefulWidget {
  /// Creates the mobile pastel home view with callbacks for opening workspace
  /// modules by index (`onOpenModule`) and launching the AI assistant (`onOpenAi`).
  const MobilePastelHome({
    super.key,
    required this.user,
    required this.onOpenModule,
    required this.onOpenAi,
  });

  final dynamic user;
  final ValueChanged<int> onOpenModule;
  final VoidCallback onOpenAi;

  /// Creates the mutable state managing filter chips and selected chart day.
  @override
  ConsumerState<MobilePastelHome> createState() => _MobilePastelHomeState();
}

class _MobilePastelHomeState extends ConsumerState<MobilePastelHome> {
  String _selectedFilter = 'All';
  int _selectedChartDay = math.max(0, DateTime.now().weekday - 1);

  /// Records an Academics navigation event and pushes `CampusAcademicsScreen`
  /// opened directly to the requested `tab` index.
  void _openAcademicsTab(int tab) {
    ref.read(workspaceActivityProvider.notifier).recordCategoryEvent('Academics');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CampusAcademicsScreen(initialTab: tab),
      ),
    );
  }

  /// Builds the scrollable mobile dashboard with pull-to-refresh support.
  @override
  Widget build(BuildContext context) {
    // Resolve adaptive light/dark theme colors from `AppColors`.
    final isDark = AppColors.isDark(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    // Watch Riverpod providers for AI companion persona, academics, and activity.
    final mochiConfig = ref.watch(mochiConfigProvider);
    final academics = ref.watch(academicsServiceProvider);
    final activity = ref.watch(workspaceActivityProvider);

    // Derive safe greeting labels from the current user profile.
    final fullName = (widget.user?.fullName as String?) ?? 'Scholar';
    final firstName = fullName.trim().split(RegExp(r'\s+')).first;
    final universityName =
        (widget.user?.universityName as String?) ?? 'Personal Workspace';

    // Compute live academic counters, falling back to cached overview metrics
    // when detailed lists have not loaded yet.
    final attendancePct = academics.attendance.isNotEmpty
        ? computeOverallAttendancePct(academics.attendance)
        : academics.overview.avgAttendance;
    final todayDayIdx = academics.timetable.indexWhere((d) => d.isToday);
    final todayClasses = todayDayIdx >= 0
        ? academics.timetable[todayDayIdx].slots.length
        : 0;
    final openTasks = academics.tasks.isNotEmpty
        ? academics.tasks.where((t) => !t.isCompleted).length
        : academics.overview.openTasks;
    final pendingAssignments = academics.assignments.isNotEmpty
        ? academics.assignments.where((a) => a.status != 'Submitted').length
        : academics.overview.pendingAssignments;
    final examCount = academics.exams.isNotEmpty
        ? academics.exams.length
        : academics.overview.upcomingExams;
    final pendingLabs = academics.practicals.where((p) => !p.completed).length;

    // Weekly chart mixes real timetable class counts + tracked activity events
    final weekDays = WorkspaceActivityNotifier.weekDays;
    final chartEntries = List.generate(weekDays.length, (i) {
      final label = weekDays[i];
      final bucket = activity.weeklyBuckets[label];
      final trackedEvents = bucket?.values.fold<int>(0, (s, v) => s + v) ?? 0;
      final ttMatch = academics.timetable.where(
        (d) => d.day.toLowerCase().startsWith(label.toLowerCase()),
      );
      final classCount = ttMatch.isEmpty ? 0 : ttMatch.first.slots.length;
      final total = classCount + trackedEvents;
      return HatchedBarEntry(
        label: label,
        value: total.toDouble(),
        tooltipText: classCount > 0 ? '$classCount cls' : '$total act',
      );
    });

    // Clamp selected bar index so weekday changes never go out of bounds.
    final safeChartIdx = _selectedChartDay.clamp(0, chartEntries.length - 1);

    // Quick-launch workspace capsules tagged by filter category.
    final capsuleCards = [
      (
        filter: 'University',
        widget: CapsuleCard(
          badgeText: 'ACADEMICS & DRIVE',
          title: 'Campus Academics',
          subtitle: 'Timetable · PYQ notes · Notices & Attendance',
          icon: Icons.school_rounded,
          iconColor: const Color(0xFF4F46E5),
          iconBackgroundColor: AppColors.pastelPeriwinkle(context),
          gradientColors: isDark
              ? const [Color(0xFF1E223A), Color(0xFF26234B)]
              : const [Color(0xFFEEEBFF), Color(0xFFE0E7FF)],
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
          iconColor: const Color(0xFFDB2777),
          iconBackgroundColor: AppColors.pastelBlush(context),
          gradientColors: isDark
              ? const [Color(0xFF2B1C2D), Color(0xFF231936)]
              : const [Color(0xFFFBE6F0), Color(0xFFFFF1E6)],
          svgAssetPath: 'assets/icons/chat.svg',
          onTap: () => widget.onOpenModule(1),
        ),
      ),
      (
        filter: 'Work',
        widget: CapsuleCard(
          badgeText: 'FREELANCE & ESCROW',
          title: 'Freelance Hub',
          subtitle: 'Marketplace · Freelancer & Client Console',
          icon: Icons.work_rounded,
          iconColor: const Color(0xFF059669),
          iconBackgroundColor: AppColors.pastelMint(context),
          gradientColors: isDark
              ? const [Color(0xFF142D27), Color(0xFF1E293B)]
              : const [Color(0xFFDDF7EE), Color(0xFFFEF3D8)],
          svgAssetPath: 'assets/icons/freelance.svg',
          onTap: () => widget.onOpenModule(2),
        ),
      ),
    ];

    // Show all capsules when 'All' is selected, otherwise match the chosen tag.
    final filteredCapsules = capsuleCards
        .where((c) => _selectedFilter == 'All' || c.filter == _selectedFilter)
        .toList();

    // Bottom padding (138) keeps the last card clear of the floating nav bar.
    return RefreshIndicator(
      onRefresh: academics.fetchAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 138),
        children: [
          // Top Greeting & Status Pill (Image 1 & 6 style)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      universityName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: isDark
                            ? const Color(0xFFA5B4FC)
                            : const Color(0xFF4F46E5),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Hello, $firstName',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                        letterSpacing: -0.7,
                      ),
                    ),
                  ],
                ),
              ),
              // Notices bell pill: opens Campus Academics directly to Notices (tab 2).
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _openAcademicsTab(2),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.notifications_none_rounded,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${academics.notices.length}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: textMain,
                        ),
                      ),
                      if (academics.notices.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFFF43F5E),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Horizontal Freelance/Admin Workspace Mode Switcher
          // Lets the user jump straight into Freelancer, Client, Agency, or Admin mode.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final m in [
                  ('FREELANCER', 'Freelancer', Icons.laptop_mac_rounded),
                  ('CLIENT', 'Client', Icons.business_center_outlined),
                  ('AGENCY', 'Agency', Icons.groups_rounded),
                  if (AdminService.hasAdminRole(
                    widget.user?.role as String?,
                    isAdminCapable: widget.user?.isAdminCapable == true,
                  ))
                    ('ADMIN', 'Admin', Icons.admin_panel_settings_outlined),
                ]) ...[
                  Builder(builder: (context) {
                    final freelanceSvc = ref.watch(freelanceServiceProvider);
                    final selected = freelanceSvc.activeWorkspaceMode == m.$1;
                    return InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () async {
                        // If the user has no agency yet, switch locally and open
                        // Freelance Hub so they can create/join one without an API error.
                        if (m.$1 == 'AGENCY' && freelanceSvc.organizations.isEmpty) {
                          freelanceSvc.activeWorkspaceMode = 'AGENCY';
                          widget.onOpenModule(2);
                          return;
                        }
                        await ref
                            .read(freelanceServiceProvider)
                            .switchWorkspaceMode(m.$1);
                        // Keep auth session state in sync; ignore if endpoint is optional.
                        try {
                          await ref
                              .read(authControllerProvider.notifier)
                              .switchWorkspaceMode(m.$1);
                        } catch (_) {}
                        widget.onOpenModule(2);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFF0F9D68)
                              : AppColors.card(context),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFF0F9D68)
                                : border,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              m.$3,
                              size: 14,
                              color: selected ? Colors.white : textMain,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              m.$2,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: selected ? Colors.white : textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Hero "Your Academic Progress" Pastel Periwinkle Card (Image 4 & 6 style)
          GestureDetector(
            onTap: () => _openAcademicsTab(1),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.pastelPeriwinkle(context),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Your Progress',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textMain.withValues(alpha: 0.78),
                              ),
                            ),
                            // Highlight warning state when attendance drops below the 75% threshold.
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: attendancePct < 75
                                    ? const Color(0xFFFEF3C7)
                                    : const Color(0xFFD1FAE5),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                attendancePct < 75 ? 'Below 75%' : 'On Track',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: attendancePct < 75
                                      ? const Color(0xFFB45309)
                                      : const Color(0xFF047857),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$attendancePct%',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: textMain,
                            letterSpacing: -0.8,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _MiniPill(label: '$todayClasses today', isDark: isDark),
                            _MiniPill(label: '$openTasks tasks', isDark: isDark),
                            _MiniPill(label: '$examCount exams', isDark: isDark),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  RadialProgressRing(
                    percentage: attendancePct.toDouble(),
                    centerTitle: '$attendancePct%',
                    centerSubtitle: 'Attend',
                    size: 86,
                    strokeWidth: 8.5,
                    progressColor: AppColors.pastelHighlightInk(context),
                    trackColor: isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.white.withValues(alpha: 0.72),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Mochi / Atlas Blush Companion Banner (blends companion transparently into banner)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.pastelBlush(context),
                  AppColors.pastelBlush(context).withValues(alpha: isDark ? 0.78 : 0.92),
                ],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                MochiAvatarWidget(
                  size: 86,
                  mood: MochiMood.happy,
                  showActPill: false,
                  allowWeb3D: false,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mochiConfig.persona == 'mochi'
                            ? 'Mochi AI · ${mochiConfig.presetName}'
                            : 'Atlas AI · ${mochiConfig.atlasPresetName}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        mochiConfig.persona == 'mochi'
                            ? 'Ask about schedules, notes, exams or customize coat.'
                            : '56+ acts · Tap, rub, or ask about academics & tasks.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: textMuted,
                        ),
                      ),
                      const SizedBox(height: 9),
                      // Primary action opens the AI chat sheet; secondary action opens Theme settings.
                      Row(
                        children: [
                          FilledButton(
                            onPressed: widget.onOpenAi,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.pastelHighlightInk(context),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 7,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              mochiConfig.persona == 'mochi' ? 'Ask Mochi' : 'Ask Atlas',
                              style: const TextStyle(fontSize: 11),
                            ),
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
                              backgroundColor: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.white.withValues(alpha: 0.72),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Theme', style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Hatched Weekly Class & Activity Chart Card (Image 1 & 2 style)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Weekly Campus Pulse',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: textMain,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${academics.selectedBranch} · Sem ${academics.selectedSemester}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Tapping a bar highlights that day's tooltip and breakdown.
                HatchedBarChart(
                  entries: chartEntries,
                  selectedIndex: safeChartIdx,
                  onSelect: (idx) => setState(() => _selectedChartDay = idx),
                  activeColor: const Color(0xFFB388FF),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2x2 Pastel Bento Feature Grid (Image 1 & 6 style)
          // Each tile deep-links into a specific Campus Academics tab index.
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 186,
            ),
            children: [
              PastelBentoTile(
                title: 'Campus Academics',
                metric: '$todayClasses Today',
                subtitle: '${academics.roomNo} · Schedule & Attendance',
                backgroundColor: AppColors.pastelPeriwinkle(context),
                icon: Icons.calendar_today_rounded,
                iconColor: const Color(0xFF4F46E5),
                actionLabel: 'Timetable',
                onTap: () => _openAcademicsTab(0),
              ),
              PastelBentoTile(
                title: 'Tasks & Due',
                metric: '${openTasks + pendingAssignments} Open',
                subtitle: '$openTasks tasks · $pendingAssignments coursework',
                backgroundColor: AppColors.pastelApricot(context),
                icon: Icons.task_alt_rounded,
                iconColor: const Color(0xFFD97706),
                actionLabel: 'Planner',
                onTap: () => _openAcademicsTab(3),
              ),
              PastelBentoTile(
                title: 'Exams & PYQs',
                metric: '${examCount + pendingLabs} Up',
                subtitle: '${academics.notes.length} notes · ${academics.questions.length} Q&As',
                backgroundColor: AppColors.pastelBlush(context),
                icon: Icons.auto_stories_rounded,
                iconColor: const Color(0xFFDB2777),
                actionLabel: 'Study',
                onTap: () => _openAcademicsTab(5),
              ),
              PastelBentoTile(
                title: 'Events & Desk',
                metric: '${academics.events.length} Events',
                subtitle: '${academics.facultyList.length} faculty · ${academics.complaints.length} tickets',
                backgroundColor: AppColors.pastelMint(context),
                icon: Icons.celebration_rounded,
                iconColor: const Color(0xFF059669),
                actionLabel: 'Explore',
                onTap: () => _openAcademicsTab(7),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Workspace Modules Filter & Capsule Cards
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

          const SizedBox(height: 12),

          ...filteredCapsules.map((item) => item.widget),
        ],
      ),
    );
  }
}

/// Compact translucent pill chip used inside the hero progress card.
class _MiniPill extends StatelessWidget {
  /// Creates a small status pill displaying `label` adapted for light/dark themes.
  const _MiniPill({required this.label, required this.isDark});
  final String label;
  final bool isDark;

  /// Builds the rounded pill badge.
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: AppColors.textMain(context),
        ),
      ),
    );
  }
}
