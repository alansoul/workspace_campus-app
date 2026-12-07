import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/design_system/orbit_components.dart';
import 'package:campus_mobile/core/design_system/orbit_tokens.dart';
import 'package:campus_mobile/core/services/activity_tracker.dart';
import 'package:campus_mobile/features/academics/data/models/academics_models.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/copilot/data/models/mochi_settings.dart';
import 'package:campus_mobile/features/copilot/presentation/widgets/mochi_avatar_widget.dart';
import 'package:campus_mobile/features/freelance/data/models/freelance_models.dart';
import 'package:campus_mobile/features/freelance/data/services/freelance_service.dart';
import 'package:campus_mobile/features/settings/presentation/screens/mochi_settings_screen.dart';
import 'package:campus_mobile/shared/widgets/pastel_bento_widgets.dart';
import '../controllers/shell_nav_provider.dart';

/// Unified Northstar Orbit Home Overview for both Android and Windows Desktop.
/// Displays strictly real API-backed academic, marketplace, and activity telemetry.
class OrbitOverviewWorkspace extends ConsumerStatefulWidget {
  const OrbitOverviewWorkspace({
    super.key,
    required this.user,
    required this.onOpenDestination,
    required this.onOpenAi,
  });

  final dynamic user;
  final void Function(
    OrbitRootDestination dest, {
    int? academicsTab,
    int? freelanceTab,
  }) onOpenDestination;
  final VoidCallback onOpenAi;

  @override
  ConsumerState<OrbitOverviewWorkspace> createState() =>
      _OrbitOverviewWorkspaceState();
}

class _OrbitOverviewWorkspaceState
    extends ConsumerState<OrbitOverviewWorkspace> {
  String _pulseFilter = 'All';
  int _selectedDay = math.max(0, DateTime.now().weekday - 1);
  MochiAction _companionAction = MochiAction.idle;
  String? _atlasActId;
  int _actionSeq = 0;
  int _boopSeq = 0;

  String _greetingPrefix() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _triggerAct(MochiAction action, {String? actId}) {
    setState(() {
      _companionAction = action;
      _atlasActId = actId;
      _actionSeq++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final academics = ref.watch(academicsServiceProvider);
    final freelance = ref.watch(freelanceServiceProvider);
    final activity = ref.watch(workspaceActivityProvider);
    final mochiCfg = ref.watch(mochiConfigProvider);

    final fullName = (widget.user?.fullName as String?) ?? 'Scholar';
    final firstName = fullName.trim().split(RegExp(r'\s+')).first;
    final universityName =
        (widget.user?.universityName as String?) ?? 'Northstar Workspace';

    final attendancePct = academics.attendance.isNotEmpty
        ? computeOverallAttendancePct(academics.attendance)
        : academics.overview.avgAttendance;
    final todayDay = academics.timetable.cast<TimetableDayModel?>().firstWhere(
          (d) => d?.isToday == true,
          orElse: () =>
              academics.timetable.isNotEmpty ? academics.timetable.first : null,
        );
    final todaySlots = todayDay?.slots ?? const <TimetableSlotModel>[];
    final openTasksCount = academics.tasks.isNotEmpty
        ? academics.tasks.where((x) => !x.isCompleted).length
        : academics.overview.openTasks;
    final pendingAssignCount = academics.assignments.isNotEmpty
        ? academics.assignments.where((a) => a.status != 'Submitted').length
        : academics.overview.pendingAssignments;
    final examCount = academics.exams.isNotEmpty
        ? academics.exams.length
        : academics.overview.upcomingExams;

    final freelanceMetrics = computeFreelanceMetrics(
      freelance.contracts,
      freelance.gigs,
    );

    final weekDays = WorkspaceActivityNotifier.weekDays;
    final chartEntries = List.generate(weekDays.length, (i) {
      final dayLabel = weekDays[i];
      final bucket = activity.weeklyBuckets[dayLabel];
      int actCount = 0;
      if (bucket != null) {
        if (_pulseFilter == 'All') {
          actCount = bucket.values.fold<int>(0, (sum, v) => sum + v);
        } else {
          actCount = bucket[_pulseFilter] ?? 0;
        }
      }
      final dayMatch = academics.timetable.where(
        (d) => d.day.toLowerCase().startsWith(dayLabel.toLowerCase()),
      );
      final classesCount = dayMatch.isEmpty ? 0 : dayMatch.first.slots.length;
      final total = _pulseFilter == 'All' ? classesCount + actCount : actCount;
      return HatchedBarEntry(
        label: dayLabel,
        value: total.toDouble(),
        tooltipText: classesCount > 0 && _pulseFilter == 'All'
            ? '$classesCount cls'
            : '$total',
      );
    });
    final safeDayIdx = _selectedDay.clamp(0, chartEntries.length - 1);

    return RefreshIndicator(
      onRefresh: () => Future.wait([
        academics.fetchAll(),
        freelance.refreshSilently(),
      ]),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop =
              constraints.maxWidth >= OrbitBreakpoints.desktopMin;
          final showRightPanel = constraints.maxWidth >= 1120;
          final horizontalPad = isDesktop ? OrbitSpacing.xl : OrbitSpacing.md;

          final headerBlock = _buildHeaderStrip(
            context: context,
            t: t,
            firstName: firstName,
            universityName: universityName,
            branch: academics.selectedBranch,
            semester: academics.selectedSemester,
            workspaceMode: freelance.activeWorkspaceMode,
            isDesktop: isDesktop,
          );

          final kpiStrip = _buildKpiStrip(
            context: context,
            isDesktop: isDesktop,
            maxWidth: constraints.maxWidth - (horizontalPad * 2),
            todayClasses: todaySlots.length,
            roomNo: academics.roomNo,
            attendancePct: attendancePct,
            openWorkCount: openTasksCount + pendingAssignCount,
            examCount: examCount,
            availableBalance: freelance.financeSummary.availableRupees,
            activeContracts: freelance.contracts.length,
            openGigs: freelanceMetrics.openGigsCount,
          );

          final mainWorkspace = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildQuickLaunchGrid(
                context: context,
                maxWidth: showRightPanel
                    ? constraints.maxWidth * 0.65
                    : constraints.maxWidth - (horizontalPad * 2),
                academics: academics,
                freelance: freelance,
              ),
              const SizedBox(height: OrbitSpacing.md),
              _buildTodayScheduleAndTasksCard(
                context: context,
                t: t,
                todaySlots: todaySlots,
                pendingTasks: openTasksCount,
                pendingAssignments: pendingAssignCount,
              ),
              const SizedBox(height: OrbitSpacing.md),
              _buildActivityPulseCard(
                context: context,
                t: t,
                chartEntries: chartEntries,
                selectedDay: safeDayIdx,
              ),
              if (!showRightPanel) ...[
                const SizedBox(height: OrbitSpacing.md),
                _buildCompanionStageCard(
                  context: context,
                  t: t,
                  mochiCfg: mochiCfg,
                  compact: !isDesktop,
                ),
                const SizedBox(height: OrbitSpacing.md),
                _buildRecentPromptsCard(context: context, t: t, activity: activity),
              ],
            ],
          );

          final inspectorColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildCompanionStageCard(
                context: context,
                t: t,
                mochiCfg: mochiCfg,
                compact: false,
              ),
              const SizedBox(height: OrbitSpacing.md),
              _buildRecentPromptsCard(context: context, t: t, activity: activity),
              const SizedBox(height: OrbitSpacing.md),
              _buildMarketplaceSummaryCard(
                context: context,
                t: t,
                freelance: freelance,
                metrics: freelanceMetrics,
              ),
            ],
          );

          return ListView(
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              isDesktop ? OrbitSpacing.lg : OrbitSpacing.md,
              horizontalPad,
              OrbitSpacing.xxl,
            ),
            children: [
              headerBlock,
              const SizedBox(height: OrbitSpacing.md),
              kpiStrip,
              const SizedBox(height: OrbitSpacing.lg),
              if (showRightPanel)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 7, child: mainWorkspace),
                    const SizedBox(width: OrbitSpacing.lg),
                    SizedBox(width: 312, child: inspectorColumn),
                  ],
                )
              else ...[
                mainWorkspace,
                const SizedBox(height: OrbitSpacing.md),
                _buildMarketplaceSummaryCard(
                  context: context,
                  t: t,
                  freelance: freelance,
                  metrics: freelanceMetrics,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeaderStrip({
    required BuildContext context,
    required OrbitThemeTokens t,
    required String firstName,
    required String universityName,
    required String branch,
    required int semester,
    required String workspaceMode,
    required bool isDesktop,
  }) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: OrbitSpacing.sm,
      spacing: OrbitSpacing.md,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: OrbitSpacing.xs,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  universityName.toUpperCase(),
                  style: OrbitTypography.eyebrow(context, color: t.primary),
                ),
                OrbitBadgePill(
                  label: '$branch · Sem $semester',
                  tone: OrbitSemanticTone.neutral,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${_greetingPrefix()}, $firstName',
              style: isDesktop
                  ? OrbitTypography.pageTitle(context)
                  : OrbitTypography.sectionTitle(context).copyWith(fontSize: 22),
            ),
          ],
        ),
        Wrap(
          spacing: OrbitSpacing.xs,
          runSpacing: OrbitSpacing.xs,
          children: [
            OrbitBadgePill(
              label: 'Role: $workspaceMode',
              icon: Icons.work_outline_rounded,
              tone: OrbitSemanticTone.indigo,
            ),
            FilledButton.icon(
              onPressed: widget.onOpenAi,
              icon: const Icon(Icons.auto_awesome_outlined, size: 16),
              label: const Text('Ask Atlas AI'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiStrip({
    required BuildContext context,
    required bool isDesktop,
    required double maxWidth,
    required int todayClasses,
    required String roomNo,
    required int attendancePct,
    required int openWorkCount,
    required int examCount,
    required int availableBalance,
    required int activeContracts,
    required int openGigs,
  }) {
    final columns = maxWidth >= 960
        ? 4
        : maxWidth >= 520
            ? 2
            : 2;
    final cards = [
      OrbitMetricCard(
        label: 'Classes Today',
        value: '$todayClasses',
        hint: roomNo,
        icon: Icons.calendar_today_outlined,
        tone: OrbitSemanticTone.blue,
        onTap: () => widget.onOpenDestination(
          OrbitRootDestination.academics,
          academicsTab: 0,
        ),
      ),
      OrbitMetricCard(
        label: 'Attendance',
        value: '$attendancePct%',
        hint: attendancePct < 75 ? 'Below 75% goal' : 'On track (75%+)',
        icon: Icons.verified_user_outlined,
        tone: attendancePct < 75
            ? OrbitSemanticTone.warning
            : OrbitSemanticTone.success,
        onTap: () => widget.onOpenDestination(
          OrbitRootDestination.academics,
          academicsTab: 1,
        ),
      ),
      OrbitMetricCard(
        label: 'Coursework & Exams',
        value: '$openWorkCount',
        hint: '$examCount upcoming exams',
        icon: Icons.assignment_outlined,
        tone: OrbitSemanticTone.coral,
        onTap: () => widget.onOpenDestination(
          OrbitRootDestination.academics,
          academicsTab: 4,
        ),
      ),
      OrbitMetricCard(
        label: 'Escrow Wallet',
        value: '₹$availableBalance',
        hint: '$activeContracts contracts · $openGigs gigs',
        icon: Icons.account_balance_wallet_outlined,
        tone: OrbitSemanticTone.indigo,
        onTap: () => widget.onOpenDestination(
          OrbitRootDestination.freelance,
          freelanceTab: 3,
        ),
      ),
    ];

    if (columns == 4) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: OrbitSpacing.sm),
          ],
        ],
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: OrbitSpacing.sm,
        mainAxisSpacing: OrbitSpacing.sm,
        mainAxisExtent: 122,
      ),
      itemBuilder: (_, i) => cards[i],
    );
  }

  Widget _buildQuickLaunchGrid({
    required BuildContext context,
    required double maxWidth,
    required AcademicsService academics,
    required FreelanceService freelance,
  }) {
    final t = context.orbit;
    final columns = maxWidth >= 600 ? 2 : 1;
    final modules = [
      (
        title: 'Academics Workspace',
        badge: '${academics.attendance.length} subjects',
        subtitle: 'Timetable, 75% attendance calculator, assignments, exams & study notes.',
        icon: Icons.school_outlined,
        tone: OrbitSemanticTone.blue,
        onTap: () => widget.onOpenDestination(
          OrbitRootDestination.academics,
          academicsTab: 9,
        ),
      ),
      (
        title: 'Freelance Marketplace',
        badge: '${freelance.marketplaceJobs.length + freelance.gigs.length} opportunities',
        subtitle: 'Upwork-style briefs, Fiverr-tier services, escrow contracts & wallet payouts.',
        icon: Icons.work_outline_rounded,
        tone: OrbitSemanticTone.indigo,
        onTap: () => widget.onOpenDestination(
          OrbitRootDestination.freelance,
          freelanceTab: 2,
        ),
      ),
      (
        title: 'Campus Messages & Calls',
        badge: 'Realtime Sync',
        subtitle: 'University channels, contract threads, communities and LiveKit calls.',
        icon: Icons.forum_outlined,
        tone: OrbitSemanticTone.success,
        onTap: () => widget.onOpenDestination(OrbitRootDestination.messages),
      ),
      (
        title: 'Atlas AI Copilot',
        badge: 'Assistant',
        subtitle: 'Query timetable & attendance, review notes or draft freelance proposals.',
        icon: Icons.auto_awesome_outlined,
        tone: OrbitSemanticTone.coral,
        onTap: () => widget.onOpenDestination(OrbitRootDestination.copilot),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const OrbitSectionHeader(
          title: 'Workspaces',
          subtitle: 'Switch seamlessly between academics, freelance projects, and collaboration.',
        ),
        const SizedBox(height: OrbitSpacing.sm),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: modules.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: OrbitSpacing.sm,
            mainAxisSpacing: OrbitSpacing.sm,
            mainAxisExtent: columns == 1 ? 112 : 132,
          ),
          itemBuilder: (context, index) {
            final item = modules[index];
            return OrbitSurfaceCard(
              onTap: item.onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(item.icon, size: 19, color: t.primary),
                      const SizedBox(width: OrbitSpacing.xs),
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: OrbitTypography.cardTitle(context),
                        ),
                      ),
                      OrbitBadgePill(label: item.badge, tone: item.tone),
                    ],
                  ),
                  Text(
                    item.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: OrbitTypography.secondary(context),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildTodayScheduleAndTasksCard({
    required BuildContext context,
    required OrbitThemeTokens t,
    required List<TimetableSlotModel> todaySlots,
    required int pendingTasks,
    required int pendingAssignments,
  }) {
    return OrbitSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrbitSectionHeader(
            title: 'Today on Campus',
            subtitle:
                '${todaySlots.length} classes · $pendingTasks tasks · $pendingAssignments coursework due',
            trailing: TextButton(
              onPressed: () => widget.onOpenDestination(
                OrbitRootDestination.academics,
                academicsTab: 0,
              ),
              child: const Text('Full Timetable'),
            ),
          ),
          const SizedBox(height: OrbitSpacing.sm),
          if (todaySlots.isEmpty)
            Text(
              'No class slots synced for today. Open Academics to manage or import your schedule.',
              style: OrbitTypography.secondary(context),
            )
          else
            ...todaySlots.take(3).map((slot) {
              return Container(
                margin: const EdgeInsets.only(bottom: OrbitSpacing.xs),
                padding: const EdgeInsets.symmetric(
                  horizontal: OrbitSpacing.sm,
                  vertical: OrbitSpacing.xs + 2,
                ),
                decoration: BoxDecoration(
                  color: t.surfaceSecondary,
                  borderRadius: BorderRadius.circular(OrbitRadius.md),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 88,
                      child: Text(
                        '${slot.startTime}–${slot.endTime}',
                        style: OrbitTypography.mono(context, size: 11.5),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slot.subjectName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: OrbitTypography.bodyMedium(context),
                          ),
                          Text(
                            '${slot.room} · ${slot.faculty}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: OrbitTypography.meta(context),
                          ),
                        ],
                      ),
                    ),
                    OrbitBadgePill(
                      label: slot.type,
                      tone: slot.type.toLowerCase().contains('practical')
                          ? OrbitSemanticTone.success
                          : OrbitSemanticTone.indigo,
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildActivityPulseCard({
    required BuildContext context,
    required OrbitThemeTokens t,
    required List<HatchedBarEntry> chartEntries,
    required int selectedDay,
  }) {
    return OrbitSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrbitSectionHeader(
            title: 'Weekly Workspace Pulse',
            subtitle: 'Timetable sessions and tracked cross-module activity.',
          ),
          const SizedBox(height: OrbitSpacing.sm),
          OrbitFilterBar(
            selectedKey: _pulseFilter,
            onSelected: (k) => setState(() => _pulseFilter = k),
            items: const [
              (key: 'All', label: 'All', icon: null),
              (key: 'Academics', label: 'Academics', icon: null),
              (key: 'Marketplace', label: 'Freelance', icon: null),
              (key: 'AI', label: 'AI', icon: null),
              (key: 'Communication', label: 'Chat', icon: null),
            ],
          ),
          const SizedBox(height: OrbitSpacing.md),
          RepaintBoundary(
            child: HatchedBarChart(
              entries: chartEntries,
              selectedIndex: selectedDay,
              onSelect: (idx) => setState(() => _selectedDay = idx),
              activeColor: t.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompanionStageCard({
    required BuildContext context,
    required OrbitThemeTokens t,
    required MochiConfig mochiCfg,
    required bool compact,
  }) {
    return OrbitSurfaceCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mochiCfg.persona == 'mochi'
                          ? 'Mochi Companion'
                          : 'Atlas AI Companion',
                      style: OrbitTypography.cardTitle(context),
                    ),
                    Text(
                      mochiCfg.persona == 'mochi'
                          ? mochiCfg.presetName
                          : 'Interactive Assistant · ${mochiCfg.atlasPresetName}',
                      style: OrbitTypography.meta(context),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Appearance Studio',
                icon: Icon(Icons.tune_rounded, size: 19, color: t.textSecondary),
                onPressed: () {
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
          const SizedBox(height: OrbitSpacing.xs),
          GestureDetector(
            onTap: () => setState(() => _boopSeq++),
            child: RepaintBoundary(
              child: MochiAvatarWidget(
                size: compact ? 104 : 156,
                mood: MochiMood.happy,
                boopTrigger: _boopSeq,
                action: _companionAction,
                atlasActId: _atlasActId,
                actionTrigger: _actionSeq,
                showActPill: false,
                allowWeb3D: false,
              ),
            ),
          ),
          const SizedBox(height: OrbitSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final act in const [
                ('Wave', MochiAction.waveTentacles, 'wave_bounce'),
                ('Spin', MochiAction.celebrateTwirl, 'rainbow_aura_twirl'),
                ('Focus', MochiAction.boop, 'love_struck_float'),
                ('Hop', MochiAction.excitedHop, 'backflip_360'),
              ])
                ActionChip(
                  label: Text(act.$1, style: const TextStyle(fontSize: 11.5)),
                  onPressed: () => _triggerAct(act.$2, actId: act.$3),
                ),
            ],
          ),
          const SizedBox(height: OrbitSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: widget.onOpenAi,
              icon: const Icon(Icons.auto_awesome_outlined, size: 16),
              label: const Text('Open Copilot Workspace'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentPromptsCard({
    required BuildContext context,
    required OrbitThemeTokens t,
    required WorkspaceActivityState activity,
  }) {
    return OrbitSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrbitSectionHeader(
            title: 'Recent AI Prompts',
            trailing: TextButton(
              onPressed: widget.onOpenAi,
              child: const Text('Ask'),
            ),
          ),
          const SizedBox(height: OrbitSpacing.xs),
          if (activity.questions.isEmpty)
            Text(
              'Prompts you ask Atlas about classes, notes, or freelance briefs appear here.',
              style: OrbitTypography.secondary(context),
            )
          else
            ...activity.questions.take(4).map((q) {
              return Container(
                margin: const EdgeInsets.only(bottom: OrbitSpacing.xs),
                padding: const EdgeInsets.all(OrbitSpacing.sm),
                decoration: BoxDecoration(
                  color: t.surfaceSecondary,
                  borderRadius: BorderRadius.circular(OrbitRadius.md),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        q.question,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: OrbitTypography.bodyMedium(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OrbitBadgePill(
                      label: q.category,
                      tone: OrbitSemanticTone.indigo,
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildMarketplaceSummaryCard({
    required BuildContext context,
    required OrbitThemeTokens t,
    required FreelanceService freelance,
    required FreelanceMetrics metrics,
  }) {
    return OrbitSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrbitSectionHeader(
            title: 'Marketplace Ledger',
            subtitle: 'Role: ${freelance.activeWorkspaceMode}',
            trailing: TextButton(
              onPressed: () => widget.onOpenDestination(
                OrbitRootDestination.freelance,
                freelanceTab: 1,
              ),
              child: const Text('Open Hub'),
            ),
          ),
          const SizedBox(height: OrbitSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Escrow Pool', style: OrbitTypography.meta(context)),
                    Text(
                      '₹${metrics.totalEscrowVolume}',
                      style: OrbitTypography.figure(context, size: 18),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Released', style: OrbitTypography.meta(context)),
                    Text(
                      '₹${metrics.releasedVolume}',
                      style: OrbitTypography.figure(
                        context,
                        size: 18,
                        color: t.success,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Briefs', style: OrbitTypography.meta(context)),
                    Text(
                      '${freelance.marketplaceJobs.length}',
                      style: OrbitTypography.figure(context, size: 18),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
