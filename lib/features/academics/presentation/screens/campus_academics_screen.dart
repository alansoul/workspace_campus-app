import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campus_mobile/core/design_system/orbit_components.dart';
import 'package:campus_mobile/core/design_system/orbit_tokens.dart';
import 'package:campus_mobile/features/dashboard/presentation/controllers/shell_nav_provider.dart';
import 'package:campus_mobile/shared/widgets/interactive_spline_chart.dart';
import 'package:campus_mobile/shared/widgets/pastel_bento_widgets.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/models/academics_models.dart';
import '../../data/services/academics_service.dart';
import '../widgets/academics_dialogs.dart';
import '../widgets/academics_extended_views.dart';
import '../widgets/academics_sidebar_sections.dart';

class CampusAcademicsScreen extends ConsumerStatefulWidget {
  const CampusAcademicsScreen({
    super.key,
    this.initialTab = 9,
    this.embedded = false,
  });

  final int initialTab;
  final bool embedded;

  @override
  ConsumerState<CampusAcademicsScreen> createState() =>
      _CampusAcademicsScreenState();
}

class _CampusAcademicsScreenState extends ConsumerState<CampusAcademicsScreen> {
  static const _branches = ['CSE', 'ECE', 'DSAI', 'MECH'];

  late int _localTab;
  int _selectedDayIndex = 0;
  bool _desktopWeekGrid = true;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _localTab = widget.initialTab;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  int _readActiveTab(WidgetRef ref) {
    if (widget.embedded) {
      return ref.watch(orbitAcademicsSectionProvider);
    }
    return _localTab;
  }

  void _setActiveTab(int tab) {
    if (widget.embedded) {
      ref.read(orbitAcademicsSectionProvider.notifier).state = tab;
    } else {
      setState(() => _localTab = tab);
    }
  }

  void _openQuickCreateMenu(AcademicsService service) {
    showOrbitAdaptiveModal<void>(
      context: context,
      desktopMaxWidth: 420,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(
          OrbitSpacing.md,
          OrbitSpacing.sm,
          OrbitSpacing.md,
          OrbitSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Academic Actions', style: OrbitTypography.sectionTitle(ctx)),
            const SizedBox(height: 4),
            Text(
              'Add schedule slots, coursework, attendance logs, or notices.',
              style: OrbitTypography.secondary(ctx),
            ),
            const SizedBox(height: OrbitSpacing.md),
            ListTile(
              leading: const Icon(Icons.task_alt_rounded),
              title: const Text('New Personal Task'),
              onTap: () {
                Navigator.pop(ctx);
                showCreateTaskDialog(context, service);
              },
            ),
            ListTile(
              leading: const Icon(Icons.assignment_outlined),
              title: const Text('New Coursework Assignment'),
              onTap: () {
                Navigator.pop(ctx);
                showCreateAssignmentDialog(context, service);
              },
            ),
            ListTile(
              leading: const Icon(Icons.schedule_rounded),
              title: const Text('Add Timetable Class Slot'),
              onTap: () {
                Navigator.pop(ctx);
                showAddTimetableSlotDialog(context, service);
              },
            ),
            ListTile(
              leading: const Icon(Icons.fact_check_outlined),
              title: const Text('Track / Adjust Subject Attendance'),
              onTap: () {
                Navigator.pop(ctx);
                showAdjustAttendanceDialog(context, service);
              },
            ),
            ListTile(
              leading: const Icon(Icons.campaign_outlined),
              title: const Text('Post Campus Notice'),
              onTap: () {
                Navigator.pop(ctx);
                showCreateNoticeDialog(
                  context,
                  service,
                  onSuccess: () => _setActiveTab(2),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload_file_outlined),
              title: const Text('Share Notes or PYQ Resource'),
              onTap: () {
                Navigator.pop(ctx);
                showCreateNoteDialog(context, service);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openDirectorySheet(AcademicsService service, int activeTab) {
    final sections = [
      (idx: 9, label: 'Overview', icon: Icons.dashboard_customize_outlined),
      (idx: 0, label: 'Timetable', icon: Icons.calendar_today_outlined),
      (idx: 1, label: 'Attendance', icon: Icons.verified_user_outlined),
      (idx: 11, label: 'Courses', icon: Icons.menu_book_outlined),
      (idx: 4, label: 'Assignments', icon: Icons.assignment_outlined),
      (idx: 3, label: 'Tasks', icon: Icons.task_alt_rounded),
      (idx: 5, label: 'Exams & Labs', icon: Icons.school_outlined),
      (idx: 6, label: 'Notes & Q&A', icon: Icons.folder_copy_outlined),
      (idx: 2, label: 'Notices', icon: Icons.campaign_outlined),
      (idx: 10, label: 'Calendar', icon: Icons.event_note_outlined),
      (idx: 7, label: 'Events', icon: Icons.celebration_outlined),
      (idx: 8, label: 'Campus Desk', icon: Icons.support_agent_outlined),
      (idx: 12, label: 'Student ID', icon: Icons.badge_outlined),
      (idx: 13, label: 'Gmail Sync', icon: Icons.sync_rounded),
    ];

    showOrbitAdaptiveModal<void>(
      context: context,
      desktopMaxWidth: 540,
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Academics Directory',
                      style: OrbitTypography.sectionTitle(ctx),
                    ),
                  ),
                  OrbitBadgePill(
                    label:
                        '${service.selectedBranch} · Sem ${service.selectedSemester}',
                    tone: OrbitSemanticTone.indigo,
                  ),
                ],
              ),
              const SizedBox(height: OrbitSpacing.md),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  itemCount: sections.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: OrbitSpacing.xs,
                    mainAxisSpacing: OrbitSpacing.xs,
                    mainAxisExtent: 76,
                  ),
                  itemBuilder: (_, i) {
                    final item = sections[i];
                    final selected = item.idx == activeTab;
                    return InkWell(
                      borderRadius: BorderRadius.circular(OrbitRadius.md),
                      onTap: () {
                        _setActiveTab(item.idx);
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(OrbitSpacing.xs),
                        decoration: BoxDecoration(
                          color: selected ? t.primary : t.surfaceSecondary,
                          borderRadius: BorderRadius.circular(OrbitRadius.md),
                          border: Border.all(
                            color: selected ? t.primary : t.border,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              item.icon,
                              size: 20,
                              color: selected ? Colors.white : t.textPrimary,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: selected ? Colors.white : t.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final service = ref.watch(academicsServiceProvider);
    final activeTab = _readActiveTab(ref);

    final overallAttendance = computeOverallAttendancePct(service.attendance);
    final isWarning = overallAttendance < 75;
    final days = service.timetable;
    final todayIdx = days.indexWhere((d) => d.isToday);
    final effectiveDayIndex = days.isEmpty
        ? 0
        : (_selectedDayIndex < days.length
            ? _selectedDayIndex
            : (todayIdx >= 0 ? todayIdx : 0));
    final activeDay = days.isNotEmpty ? days[effectiveDayIndex] : null;
    final todayClasses = todayIdx >= 0 ? days[todayIdx].slots.length : 0;

    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    final user = (!isTestBinding || ref.exists(authControllerProvider))
        ? ref.watch(authControllerProvider).valueOrNull
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isDesktop = maxW >= OrbitBreakpoints.desktopMin;

    final primaryPills = [
      (key: '9', label: 'Overview', icon: Icons.dashboard_customize_outlined),
      (key: '0', label: 'Timetable', icon: Icons.calendar_today_outlined),
      (
        key: '1',
        label: 'Attendance (${service.attendance.length})',
        icon: Icons.verified_user_outlined,
      ),
      (
        key: '4',
        label: 'Assignments (${service.assignments.length})',
        icon: Icons.assignment_outlined,
      ),
      (key: '5', label: 'Exams & Labs', icon: Icons.school_outlined),
      (key: '6', label: 'Notes & Q&A', icon: Icons.folder_copy_outlined),
      (
        key: '2',
        label: 'Notices (${service.notices.length})',
        icon: Icons.campaign_outlined,
      ),
      (key: '3', label: 'Tasks', icon: Icons.task_alt_rounded),
    ];

    final mainList = RefreshIndicator(
      onRefresh: service.fetchAll,
      child: ListView(
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(
          isDesktop ? OrbitSpacing.xl : OrbitSpacing.md,
          isDesktop ? OrbitSpacing.lg : OrbitSpacing.md,
          isDesktop ? OrbitSpacing.xl : OrbitSpacing.md,
          OrbitSpacing.xxl,
        ),
        children: [
          _buildContextBanner(
            context: context,
            t: t,
            service: service,
            overallAttendance: overallAttendance,
            isWarning: isWarning,
            todayClasses: todayClasses,
            activeTab: activeTab,
            isDesktop: isDesktop,
          ),
          if (!isDesktop) ...[
            const SizedBox(height: OrbitSpacing.sm),
            OrbitFilterBar(
              selectedKey: activeTab.toString(),
              onSelected: (k) => _setActiveTab(int.parse(k)),
              items: primaryPills,
              trailing: SizedBox(
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: () => _openDirectorySheet(service, activeTab),
                  icon: const Icon(Icons.grid_view_rounded, size: 15),
                  label: const Text('All'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: OrbitSpacing.md),
          if (service.errorMessage != null) ...[
            OrbitErrorBanner(
              message: service.errorMessage!,
              onRetry: service.fetchAll,
            ),
            const SizedBox(height: OrbitSpacing.sm),
          ],
          if (service.isLoading)
            const OrbitLoadingState(lines: 3)
          else
            _buildSectionBody(
              context: context,
              t: t,
              service: service,
              activeTab: activeTab,
              days: days,
              effectiveDayIndex: effectiveDayIndex,
              activeDay: activeDay,
              overallAttendance: overallAttendance,
              isWarning: isWarning,
              isDesktop: isDesktop,
              user: user,
            ),
        ],
      ),
    );

    final body = isDesktop && !widget.embedded
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StandaloneAcademicsSidebar(
                service: service,
                user: user,
                activeTab: activeTab,
                onSelectTab: _setActiveTab,
                onQuickAdd: () => _openQuickCreateMenu(service),
              ),
              Expanded(child: mainList),
            ],
          )
        : mainList;

    if (widget.embedded) return body;

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.surface,
        shape: Border(bottom: BorderSide(color: t.border)),
        title: const Text('Academics'),
        actions: [
          IconButton(
            tooltip: 'All Sections',
            icon: const Icon(Icons.grid_view_rounded),
            onPressed: () => _openDirectorySheet(service, activeTab),
          ),
          IconButton(
            tooltip: 'Quick Add',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _openQuickCreateMenu(service),
          ),
        ],
      ),
      body: body,
    );
      },
    );
  }

  Widget _buildContextBanner({
    required BuildContext context,
    required OrbitThemeTokens t,
    required AcademicsService service,
    required int overallAttendance,
    required bool isWarning,
    required int todayClasses,
    required int activeTab,
    required bool isDesktop,
  }) {
    final openTasks = service.tasks.where((x) => !x.isCompleted).length;
    return OrbitSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: OrbitSpacing.xs,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OrbitBadgePill(
                          label:
                              '${service.selectedBranch} · Sem ${service.selectedSemester}',
                          tone: OrbitSemanticTone.indigo,
                        ),
                        OrbitBadgePill(
                          label: isWarning ? 'Below 75%' : '75% Safe',
                          tone: isWarning
                              ? OrbitSemanticTone.warning
                              : OrbitSemanticTone.success,
                          showDot: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: OrbitSpacing.xs),
                    Wrap(
                      spacing: OrbitSpacing.sm,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '$overallAttendance%',
                          style: OrbitTypography.figure(context, size: 30),
                        ),
                        Text(
                          '$todayClasses classes today · $openTasks open tasks · ${service.roomNo}',
                          style: OrbitTypography.secondary(context),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: OrbitSpacing.sm),
              RadialProgressRing(
                percentage: overallAttendance.toDouble(),
                centerTitle: '$overallAttendance%',
                centerSubtitle: 'Att.',
                size: isDesktop ? 76 : 64,
                strokeWidth: 7,
                progressColor: isWarning ? t.warning : t.primary,
                trackColor: t.surfaceSecondary,
              ),
            ],
          ),
          const SizedBox(height: OrbitSpacing.sm),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: service.selectedBranch,
                  isExpanded: true,
                  items: _branches
                      .map((b) => DropdownMenuItem(
                            value: b,
                            child: Text(b, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) service.updateMatrix(branch: v);
                  },
                  decoration: const InputDecoration(labelText: 'Branch'),
                ),
              ),
              const SizedBox(width: OrbitSpacing.sm),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: service.selectedSemester,
                  isExpanded: true,
                  items: [1, 2, 3, 4, 5, 6, 7, 8]
                      .map(
                        (sem) => DropdownMenuItem(
                          value: sem,
                          child: Text('Sem $sem', overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) service.updateMatrix(semester: v);
                  },
                  decoration: const InputDecoration(labelText: 'Semester'),
                ),
              ),
              if (isDesktop) ...[
                const SizedBox(width: OrbitSpacing.sm),
                FilledButton.icon(
                  onPressed: () => _openQuickCreateMenu(service),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Add Entry'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionBody({
    required BuildContext context,
    required OrbitThemeTokens t,
    required AcademicsService service,
    required int activeTab,
    required List<TimetableDayModel> days,
    required int effectiveDayIndex,
    required TimetableDayModel? activeDay,
    required int overallAttendance,
    required bool isWarning,
    required bool isDesktop,
    required dynamic user,
  }) {
    if (activeTab == 0) {
      return _buildTimetableSection(
        context: context,
        t: t,
        service: service,
        days: days,
        effectiveDayIndex: effectiveDayIndex,
        activeDay: activeDay,
        isDesktop: isDesktop,
      );
    }
    if (activeTab == 1) {
      return _buildAttendanceSection(
        context: context,
        t: t,
        service: service,
        overallAttendance: overallAttendance,
        isWarning: isWarning,
        isDesktop: isDesktop,
      );
    }
    if (activeTab == 2) {
      return _buildNoticesSection(context, t, service);
    }
    if (activeTab == 3) return TasksSection(service: service);
    if (activeTab == 4) return AssignmentsSection(service: service);
    if (activeTab == 5) return ExamsAndPracticalsSection(service: service);
    if (activeTab == 6) return NotesAndForumSection(service: service);
    if (activeTab == 7) return EventsSection(service: service);
    if (activeTab == 8) return CampusDeskSection(service: service);
    if (activeTab == 9) {
      return AcademicOverviewHubView(
        service: service,
        user: user,
        onSelectTab: _setActiveTab,
      );
    }
    if (activeTab == 10) return AcademicCalendarView(service: service);
    if (activeTab == 11) return AcademicSubjectsView(service: service);
    if (activeTab == 12) return AcademicStudentProfileView(service: service);
    return AcademicMcpSyncView(service: service);
  }

  Widget _buildTimetableSection({
    required BuildContext context,
    required OrbitThemeTokens t,
    required AcademicsService service,
    required List<TimetableDayModel> days,
    required int effectiveDayIndex,
    required TimetableDayModel? activeDay,
    required bool isDesktop,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrbitSectionHeader(
          title: 'Class Schedule',
          subtitle: 'Synced timetable slots across lectures and labs.',
          trailing: Wrap(
            spacing: OrbitSpacing.xs,
            children: [
              if (isDesktop && days.length > 1)
                SizedBox(
                  width: 196,
                  child: OrbitSegmentedTabs<bool>(
                    selectedValue: _desktopWeekGrid,
                    onChanged: (v) => setState(() => _desktopWeekGrid = v),
                    items: const [
                      (value: true, label: 'Week', icon: Icons.view_week_outlined),
                      (value: false, label: 'Day', icon: Icons.view_day_outlined),
                    ],
                  ),
                ),
              FilledButton.tonalIcon(
                onPressed: () => showAddTimetableSlotDialog(context, service),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add Slot'),
              ),
            ],
          ),
        ),
        const SizedBox(height: OrbitSpacing.sm),
        if (days.isEmpty)
          OrbitEmptyState(
            icon: Icons.calendar_today_outlined,
            title: 'No Timetable Slots Found',
            message:
                'Add class sessions manually or switch Branch/Semester above to load department schedules.',
            actionLabel: 'Add Class Slot',
            onAction: () => showAddTimetableSlotDialog(context, service),
          )
        else if (isDesktop && _desktopWeekGrid && days.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: days.map((day) {
                return Container(
                  width: 248,
                  margin: const EdgeInsets.only(right: OrbitSpacing.sm),
                  child: OrbitSurfaceCard(
                    accentBorderColor: day.isToday ? t.primary : t.border,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                day.day,
                                style: OrbitTypography.cardTitle(context),
                              ),
                            ),
                            if (day.isToday)
                              const OrbitBadgePill(
                                label: 'Today',
                                tone: OrbitSemanticTone.indigo,
                                showDot: true,
                              ),
                          ],
                        ),
                        const SizedBox(height: OrbitSpacing.sm),
                        if (day.slots.isEmpty)
                          Text(
                            'No classes scheduled.',
                            style: OrbitTypography.meta(context),
                          )
                        else
                          ...day.slots.map(
                            (slot) => Container(
                              margin: const EdgeInsets.only(bottom: OrbitSpacing.xs),
                              padding: const EdgeInsets.all(OrbitSpacing.sm),
                              decoration: BoxDecoration(
                                color: t.surfaceSecondary,
                                borderRadius: BorderRadius.circular(OrbitRadius.md),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        '${slot.startTime}–${slot.endTime}',
                                        style: OrbitTypography.mono(
                                          context,
                                          size: 11,
                                        ),
                                      ),
                                      OrbitBadgePill(
                                        label: slot.type,
                                        tone: slot.type
                                                .toLowerCase()
                                                .contains('practical')
                                            ? OrbitSemanticTone.success
                                            : OrbitSemanticTone.blue,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    slot.subjectName,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: OrbitTypography.bodyMedium(context),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${slot.room} · ${slot.faculty}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: OrbitTypography.meta(context),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          )
        else ...[
          OrbitFilterBar(
            selectedKey: effectiveDayIndex.toString(),
            onSelected: (k) =>
                setState(() => _selectedDayIndex = int.parse(k)),
            items: List.generate(days.length, (i) {
              final d = days[i];
              return (
                key: i.toString(),
                label: d.isToday ? '${d.day} · Today' : d.day,
                icon: null,
              );
            }),
          ),
          const SizedBox(height: OrbitSpacing.sm),
          if (activeDay == null || activeDay.slots.isEmpty)
            const OrbitEmptyState(
              icon: Icons.event_available_outlined,
              title: 'Free Schedule',
              message: 'No classes are scheduled for this day.',
            )
          else
            ...activeDay.slots.map(
              (slot) => Padding(
                padding: const EdgeInsets.only(bottom: OrbitSpacing.xs),
                child: OrbitSurfaceCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 78,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              slot.startTime,
                              style: OrbitTypography.figure(context, size: 15),
                            ),
                            Text(
                              slot.endTime,
                              style: OrbitTypography.meta(context),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    slot.subjectName,
                                    style: OrbitTypography.cardTitle(context),
                                  ),
                                ),
                                OrbitBadgePill(
                                  label: slot.type,
                                  tone: slot.type
                                          .toLowerCase()
                                          .contains('practical')
                                      ? OrbitSemanticTone.success
                                      : OrbitSemanticTone.indigo,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${slot.room} · ${slot.faculty}',
                              style: OrbitTypography.secondary(context),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildAttendanceSection({
    required BuildContext context,
    required OrbitThemeTokens t,
    required AcademicsService service,
    required int overallAttendance,
    required bool isWarning,
    required bool isDesktop,
  }) {
    final subjectCards = service.attendance.map((sub) {
      final below75 = sub.isBelowStatutory75;
      return OrbitSurfaceCard(
        accentBorderColor: below75 ? t.warning : t.border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    sub.subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: OrbitTypography.cardTitle(context),
                  ),
                ),
                Text(
                  '${sub.attendancePct}%',
                  style: OrbitTypography.figure(
                    context,
                    size: 19,
                    color: below75 ? t.warning : t.success,
                  ),
                ),
                IconButton(
                  tooltip: 'Adjust numbers',
                  icon: Icon(Icons.edit_outlined, size: 17, color: t.textMuted),
                  onPressed: () => showAdjustAttendanceDialog(
                    context,
                    service,
                    existing: sub,
                  ),
                ),
              ],
            ),
            Text(
              below75 && sub.classesNeededFor75 > 0
                  ? '${sub.attended}/${sub.totalClasses} classes · Attend next ${sub.classesNeededFor75} for 75%'
                  : '${sub.attended}/${sub.totalClasses} classes attended',
              style: OrbitTypography.meta(
                context,
                color: below75 ? t.warning : t.textSecondary,
              ),
            ),
            const SizedBox(height: OrbitSpacing.xs),
            OrbitProgressBar(
              value: (sub.attendancePct.clamp(0, 100)) / 100,
              color: below75 ? t.warning : t.success,
            ),
            const SizedBox(height: OrbitSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        service.logClassAttendance(sub.subject, true),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text('Present'),
                  ),
                ),
                const SizedBox(width: OrbitSpacing.xs),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        service.logClassAttendance(sub.subject, false),
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text('Missed'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrbitSectionHeader(
          title: 'Statutory 75% Attendance',
          subtitle: 'Live course attendance and minimum threshold tracking.',
          trailing: FilledButton.tonalIcon(
            onPressed: () => showAdjustAttendanceDialog(context, service),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Track Subject'),
          ),
        ),
        const SizedBox(height: OrbitSpacing.sm),
        if (service.attendance.isNotEmpty) ...[
          RepaintBoundary(
            child: InteractiveSplineChart(
              title: 'Attendance Trajectory by Course',
              subtitle: 'Drag or tap courses · 75% statutory benchmark',
              accentColor: t.primary,
              thresholdValue: 75,
              thresholdLabel: '75% Min',
              maxValueOverride: 100,
              height: 156,
              points: service.attendance.take(8).map((a) {
                final short = a.subject.length > 8
                    ? '${a.subject.substring(0, 7)}…'
                    : a.subject;
                return SplineDataPoint(
                  label: short,
                  value: a.attendancePct.toDouble(),
                  displayValue: '${a.attendancePct}%',
                  meta: '${a.attended}/${a.totalClasses} classes',
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: OrbitSpacing.sm),
        ],
        if (service.attendance.isEmpty)
          OrbitEmptyState(
            icon: Icons.verified_user_outlined,
            title: 'No Attendance Records',
            message:
                'Track your enrolled courses here to monitor 75% compliance automatically.',
            actionLabel: 'Add Subject',
            onAction: () => showAdjustAttendanceDialog(context, service),
          )
        else if (isDesktop && subjectCards.length > 1)
          LayoutBuilder(
            builder: (context, box) {
              final cols = box.maxWidth >= 760 ? 2 : 1;
              if (cols == 1) {
                return Column(
                  children: subjectCards
                      .map((c) => Padding(
                            padding:
                                const EdgeInsets.only(bottom: OrbitSpacing.sm),
                            child: c,
                          ))
                      .toList(),
                );
              }
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: subjectCards.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: OrbitSpacing.sm,
                  mainAxisSpacing: OrbitSpacing.sm,
                  mainAxisExtent: 176,
                ),
                itemBuilder: (_, i) => subjectCards[i],
              );
            },
          )
        else
          ...subjectCards.map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: OrbitSpacing.sm),
              child: c,
            ),
          ),
      ],
    );
  }

  Widget _buildNoticesSection(
    BuildContext context,
    OrbitThemeTokens t,
    AcademicsService service,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrbitSectionHeader(
          title: 'Campus Notices',
          subtitle: 'University announcements and Gmail bulletin imports.',
          trailing: FilledButton.tonalIcon(
            onPressed: () => showCreateNoticeDialog(
              context,
              service,
              onSuccess: () => _setActiveTab(2),
            ),
            icon: const Icon(Icons.campaign_outlined, size: 16),
            label: const Text('Post Notice'),
          ),
        ),
        const SizedBox(height: OrbitSpacing.sm),
        OrbitSurfaceCard(
          subtle: true,
          child: Row(
            children: [
              Icon(Icons.mark_email_read_outlined, color: t.primary),
              const SizedBox(width: OrbitSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.gmailConnected
                          ? 'Gmail Synced (${service.gmailEmail ?? 'Connected'})'
                          : 'Campus Gmail Inbox Sync',
                      style: OrbitTypography.cardTitle(context).copyWith(
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      service.lastSyncStatus ??
                          'Scan official college circulars directly into Notices.',
                      style: OrbitTypography.meta(context),
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                onPressed: () async {
                  final msg = await service.runGmailInboxSync();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(msg)));
                },
                child: const Text('Sync'),
              ),
            ],
          ),
        ),
        const SizedBox(height: OrbitSpacing.sm),
        if (service.notices.isEmpty)
          OrbitEmptyState(
            icon: Icons.campaign_outlined,
            title: 'No Notices Published',
            message: 'Post a bulletin or run Gmail Sync to import notices.',
            actionLabel: 'Post Notice',
            onAction: () => showCreateNoticeDialog(context, service),
          )
        else
          ...service.notices.map(
            (notice) => Padding(
              padding: const EdgeInsets.only(bottom: OrbitSpacing.sm),
              child: OrbitSurfaceCard(
                accentBorderColor: notice.isImportant ? t.error : t.border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        OrbitBadgePill(
                          label: notice.isImportant ? 'Priority' : notice.category,
                          icon: notice.isImportant
                              ? Icons.priority_high_rounded
                              : null,
                          tone: notice.isImportant
                              ? OrbitSemanticTone.error
                              : OrbitSemanticTone.indigo,
                        ),
                        const Spacer(),
                        Text(notice.dateStr, style: OrbitTypography.meta(context)),
                      ],
                    ),
                    const SizedBox(height: OrbitSpacing.xs),
                    Text(notice.title, style: OrbitTypography.cardTitle(context)),
                    const SizedBox(height: 4),
                    Text(notice.summary, style: OrbitTypography.secondary(context)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StandaloneAcademicsSidebar extends StatelessWidget {
  const _StandaloneAcademicsSidebar({
    required this.service,
    required this.user,
    required this.activeTab,
    required this.onSelectTab,
    required this.onQuickAdd,
  });

  final AcademicsService service;
  final dynamic user;
  final int activeTab;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final t = context.orbit;
    final items = [
      (9, 'Overview', Icons.dashboard_customize_outlined),
      (0, 'Timetable', Icons.calendar_today_outlined),
      (1, 'Attendance (${service.attendance.length})',
          Icons.verified_user_outlined),
      (11, 'Courses', Icons.menu_book_outlined),
      (3, 'Tasks (${service.tasks.where((x) => !x.isCompleted).length})',
          Icons.task_alt_rounded),
      (4, 'Assignments (${service.assignments.length})',
          Icons.assignment_outlined),
      (5, 'Exams & Labs', Icons.school_outlined),
      (6, 'Notes & Q&A', Icons.folder_copy_outlined),
      (2, 'Notices (${service.notices.length})', Icons.campaign_outlined),
      (10, 'Calendar', Icons.event_note_outlined),
      (7, 'Events (${service.events.length})', Icons.celebration_outlined),
      (8, 'Campus Desk', Icons.support_agent_outlined),
      (12, 'Student Profile', Icons.badge_outlined),
      (13, 'Gmail & Sync', Icons.sync_rounded),
    ];

    return Container(
      width: 240,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: t.border)),
      ),
      child: Material(
        color: t.surface,
        child: Column(
          children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Academic Hub',
                          style: OrbitTypography.cardTitle(context)),
                      Text(
                        '${service.selectedBranch} · Sem ${service.selectedSemester}',
                        style: OrbitTypography.meta(context),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Add Academic Entry',
                  onPressed: onQuickAdd,
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final item = items[i];
                final selected = activeTab == item.$1;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    selected: selected,
                    selectedTileColor: t.primarySoft,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(OrbitRadius.sm),
                    ),
                    leading: Icon(
                      item.$3,
                      size: 16,
                      color: selected ? t.primary : t.textSecondary,
                    ),
                    title: Text(
                      item.$2,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? t.primary : t.textPrimary,
                      ),
                    ),
                    onTap: () => onSelectTab(item.$1),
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
