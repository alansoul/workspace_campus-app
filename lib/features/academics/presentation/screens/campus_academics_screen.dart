// ============================================================================
// campus_academics_screen.dart
// Purpose: Main Campus Academics hub screen for timetable, attendance,
//   notices, tasks, assignments, exams, practicals, notes, calendar, and
//   student profile details.
// Role in app: Primary entry screen for the Academics feature (either standalone
//   with a Scaffold or embedded inside a parent navigation shell). Watches
//   `academicsServiceProvider` and `authControllerProvider`, listens to
//   `chatServiceProvider.timetableUpdatedStream` for live syncs, and renders a
//   responsive sidebar layout on desktop (`width >= 900`) or mobile hub view.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../../../shared/widgets/interactive_spline_chart.dart';
import '../../../../shared/widgets/pastel_bento_widgets.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../chat/data/services/chat_service.dart';
import '../../data/models/academics_models.dart';
import '../../data/services/academics_service.dart';
import '../widgets/academic_whatsapp_and_lostfound_widgets.dart';
import '../widgets/academics_dialogs.dart';
import '../widgets/academics_extended_views.dart';
import '../widgets/academics_sidebar_sections.dart';

/// Main Campus Academics screen supporting both standalone and embedded modes.
///
/// Displays the student's attendance overview, branch/semester/batch filters,
/// and 15 switchable academic workspace tabs across desktop and mobile layouts.
class CampusAcademicsScreen extends ConsumerStatefulWidget {
  /// Creates a `CampusAcademicsScreen` optionally starting on `initialTab`
  /// and hiding its outer `Scaffold` when `embedded` is `true`.
  const CampusAcademicsScreen({
    super.key,
    this.initialTab = 0,
    this.embedded = false,
  });

  /// Zero-based tab index selected when the screen first mounts (defaults to `0`, Schedule).
  final int initialTab;

  /// When `true`, omits the outer `Scaffold` and `AppBar` so the screen fits inside another shell.
  final bool embedded;

  /// Creates the mutable state object that manages tab selection and live sync listeners.
  @override
  ConsumerState<CampusAcademicsScreen> createState() =>
      _CampusAcademicsScreenState();
}

/// State for `CampusAcademicsScreen`, handling lifecycle refreshes and timetable updates.
class _CampusAcademicsScreenState extends ConsumerState<CampusAcademicsScreen>
    with WidgetsBindingObserver {
  /// Available engineering branches shown in the academic filter dropdown.
  static const _branches = ['CSE', 'ECE', 'AIML', 'DSAI', 'MECH'];

  /// Available lab/class batch filters shown alongside branch and semester.
  static const _batches = ['All', 'Batch A', 'Batch B', 'Lab B1', 'Lab B2'];

  /// Currently selected academic hub tab index (`0`..`14`).
  late int _activeTab;

  /// User-selected weekday index in the timetable; `null` defaults to today's schedule.
  int? _selectedDayIndex;

  /// Subscription for real-time timetable update events broadcast over chat/socket sync.
  StreamSubscription<Map<String, dynamic>>? _timetableSub;

  /// Initializes the starting tab, registers app lifecycle observation, and hooks live timetable syncs.
  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    // Observe app foreground/background transitions so academic data stays fresh.
    WidgetsBinding.instance.addObserver(this);
    // Wait until the first frame completes before reading Riverpod providers safely.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _timetableSub =
          ref.read(chatServiceProvider).timetableUpdatedStream.listen((event) {
        if (!mounted) return;
        final svc = ref.read(academicsServiceProvider);
        final evtBranch = event['branch']?.toString().trim().toUpperCase();
        final evtSem = (event['semester'] as num?)?.toInt();
        // Refresh only when the event is global or matches the active branch and semester.
        if (evtBranch == null ||
            evtBranch.isEmpty ||
            (evtBranch == svc.selectedBranch.toUpperCase() &&
                (evtSem == null || evtSem == svc.selectedSemester))) {
          svc.fetchAll();
        }
      });
    });
  }

  /// Refreshes all academic data whenever the user returns to the app from the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.read(academicsServiceProvider).fetchAll();
    }
  }

  /// Unregisters the lifecycle observer and cancels the timetable stream subscription.
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timetableSub?.cancel();
    super.dispose();
  }

  /// Opens a modal bottom sheet with shortcuts for common academic creation dialogs.
  void _openQuickCreateMenu(AcademicsService service) {
    // Present quick-create options in a rounded bottom sheet that closes before opening each dialog.
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: Wrap(
            runSpacing: 8,
            children: [
              // Drag handle indicator at the top of the bottom sheet.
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
                'Quick University Action',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMain(ctx),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.task_alt_rounded),
                title: const Text('New Personal Task'),
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateTaskDialog(context, service);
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
                title: const Text('Track / Adjust Course Attendance'),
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
                    onSuccess: () => setState(() => _activeTab = 2),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.upload_file_rounded),
                title: const Text('Upload Notes / PYQ File'),
                onTap: () {
                  Navigator.pop(ctx);
                  showCreateNoteDialog(context, service);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the responsive Academics UI with hero summary, filters, tab switcher, and active section body.
  @override
  Widget build(BuildContext context) {
    // Watch the academics service so any data or filter change rebuilds the screen.
    final service = ref.watch(academicsServiceProvider);
    final isDark = AppColors.isDark(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    // Flag overall attendance below the university's 75% statutory minimum.
    final overallAttendance = computeOverallAttendancePct(service.attendance);
    final isWarning = overallAttendance < 75;

    // Determine which timetable day to display: user-picked day, else today, else the first day.
    final days = service.timetable;
    final todayIdx = days.indexWhere((d) => d.isToday);
    final effectiveDayIndex = days.isEmpty
        ? 0
        : (_selectedDayIndex != null && _selectedDayIndex! < days.length
            ? _selectedDayIndex!
            : (todayIdx >= 0 ? todayIdx : 0));
    final activeDay = days.isNotEmpty ? days[effectiveDayIndex] : null;
    final todayClasses = (todayIdx >= 0 ? days[todayIdx].slots.length : 0);

    // In widget tests, `authControllerProvider` may not be overridden; guard before watching it.
    final isTestBinding =
        WidgetsBinding.instance.runtimeType.toString().contains('TestWidgetsFlutterBinding');
    final user = (!isTestBinding || ref.exists(authControllerProvider))
        ? ref.watch(authControllerProvider).value
        : null;
    // Switch from single-column mobile layout to sidebar rail + content layout at width >= 900.
    final isDesktop = MediaQuery.sizeOf(context).width >= 900;

    // Secondary workspace tabs rendered in the horizontal pill bar and mobile hub directory.
    final extendedTabs = [
      (idx: 9, label: 'Dashboard', icon: Icons.dashboard_customize_outlined),
      (idx: 10, label: 'Calendar', icon: Icons.event_note_outlined),
      (idx: 11, label: 'Subjects', icon: Icons.menu_book_outlined),
      (idx: 6, label: 'Lecture Drive', icon: Icons.folder_copy_outlined),
      (idx: 4, label: 'Assignments (${service.assignments.length})', icon: Icons.assignment_outlined),
      (idx: 14, label: 'Practicals (${service.practicals.length})', icon: Icons.science_outlined),
      (idx: 5, label: 'Exams (${service.exams.length})', icon: Icons.school_outlined),
      (idx: 3, label: 'Tasks (${service.tasks.where((t) => !t.isCompleted).length})', icon: Icons.task_alt_rounded),
      (idx: 7, label: 'Events (${service.events.length})', icon: Icons.celebration_outlined),
      (idx: 8, label: 'Resources', icon: Icons.support_agent_outlined),
      (idx: 13, label: 'MCP & Plugins', icon: Icons.hub_outlined),
      (idx: 12, label: 'Info & Profile', icon: Icons.badge_outlined),
    ];

    // Opens a 3-column grid modal so mobile users can jump to any of the 15 academic sections.
    void openHubDirectorySheet() {
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: card,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (ctx) {
          final allTools = [
            (idx: 9, label: 'Dashboard', icon: Icons.dashboard_customize_rounded, tint: AppColors.pastelPeriwinkle(ctx)),
            (idx: 0, label: 'Timetable', icon: Icons.calendar_today_rounded, tint: AppColors.pastelSky(ctx)),
            (idx: 10, label: 'Calendar', icon: Icons.event_note_rounded, tint: AppColors.pastelApricot(ctx)),
            (idx: 11, label: 'Subjects', icon: Icons.menu_book_rounded, tint: AppColors.pastelPeriwinkle(ctx)),
            (idx: 6, label: 'Lecture Drive', icon: Icons.folder_copy_rounded, tint: AppColors.pastelMint(ctx)),
            (idx: 4, label: 'Assignments', icon: Icons.assignment_rounded, tint: AppColors.pastelSky(ctx)),
            (idx: 14, label: 'Practicals', icon: Icons.science_rounded, tint: AppColors.pastelMint(ctx)),
            (idx: 5, label: 'Exams', icon: Icons.school_rounded, tint: AppColors.pastelBlush(ctx)),
            (idx: 1, label: 'Attendance', icon: Icons.verified_user_rounded, tint: AppColors.pastelMint(ctx)),
            (idx: 3, label: 'Tasks', icon: Icons.task_alt_rounded, tint: AppColors.pastelPeriwinkle(ctx)),
            (idx: 2, label: 'Notices', icon: Icons.campaign_rounded, tint: AppColors.pastelApricot(ctx)),
            (idx: 7, label: 'Events', icon: Icons.celebration_rounded, tint: AppColors.pastelBlush(ctx)),
            (idx: 8, label: 'Resources', icon: Icons.support_agent_rounded, tint: AppColors.pastelMint(ctx)),
            (idx: 13, label: 'MCP & Plugins', icon: Icons.hub_rounded, tint: AppColors.pastelSky(ctx)),
            (idx: 12, label: 'Info & Profile', icon: Icons.badge_rounded, tint: AppColors.pastelBlush(ctx)),
          ];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Academic Hub Directory',
                          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: textMain),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.pastelPeriwinkle(ctx),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${service.selectedBranch} · Sem ${service.selectedSemester}',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: textMain),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: GridView.builder(
                      shrinkWrap: true,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 9,
                        mainAxisSpacing: 9,
                        childAspectRatio: 1.18,
                      ),
                      itemCount: allTools.length,
                      itemBuilder: (_, i) {
                        final tool = allTools[i];
                        final selected = _activeTab == tool.idx;
                        final activeColor = AppColors.pastelHighlightInk(ctx);
                        return InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () {
                            setState(() => _activeTab = tool.idx);
                            Navigator.pop(ctx);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: selected ? activeColor : tool.tint,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: selected ? activeColor : border,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(tool.icon, size: 22, color: selected ? Colors.white : textMain),
                                const SizedBox(height: 6),
                                Text(
                                  tool.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: selected ? Colors.white : textMain,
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
            ),
          );
        },
      );
    }

    // Main scrollable column supporting pull-to-refresh across all active tabs.
    final content = RefreshIndicator(
      onRefresh: service.fetchAll,
      child: ListView(
        // Add extra bottom clearance when embedded inside a shell with a bottom navigation bar.
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          widget.embedded ? 116 : 36,
        ),
        children: [
            // Pastel Studio Bento Progress Hero (Image 4 & 6 style)
            Container(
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : Colors.white.withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${service.selectedBranch} · Sem ${service.selectedSemester} · ${service.roomNo}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: textMain,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.end,
                              children: [
                                Text(
                                  '$overallAttendance%',
                                  style: TextStyle(
                                    color: textMain,
                                    fontSize: 34,
                                    fontWeight: FontWeight.w800,
                                    height: 1,
                                    letterSpacing: -0.8,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isWarning
                                        ? const Color(0xFFFEF3C7)
                                        : const Color(0xFFD1FAE5),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    service.attendance.isEmpty
                                        ? 'No attendance logs'
                                        : (isWarning
                                            ? 'Below 75% goal'
                                            : '75% Statutory Safe'),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: service.attendance.isEmpty
                                          ? const Color(0xFF047857)
                                          : (isWarning
                                              ? const Color(0xFFB45309)
                                              : const Color(0xFF047857)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Circular attendance ring visualizing progress toward the 75% goal.
                      const SizedBox(width: 10),
                      RadialProgressRing(
                        percentage: overallAttendance.toDouble(),
                        centerTitle: service.attendance.isEmpty
                            ? '0%'
                            : (isWarning ? 'Goal' : 'Safe'),
                        centerSubtitle: '75%+',
                        size: 76,
                        strokeWidth: 7.5,
                        progressColor: isWarning && service.attendance.isNotEmpty
                            ? AppColors.warning
                            : AppColors.pastelHighlightInk(context),
                        trackColor: isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : Colors.white.withValues(alpha: 0.65),
                      ),
                    ],
                  ),
                  // Three quick KPI tiles: today's class count, next exam, and bulletin count.
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _AcademicHeroStat(
                          label: 'Classes Today',
                          value: '$todayClasses',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _AcademicHeroStat(
                          label: 'Next Exam',
                          value: service.exams.isNotEmpty
                              ? service.exams.first.subject
                              : 'None',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _AcademicHeroStat(
                          label: 'Bulletins',
                          value: '${service.notices.length}',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Matrix Controls (Branch, Semester & Batch)
            // Selecting any filter resets the chosen day index and reloads matching backend records.
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _branches.contains(service.selectedBranch)
                        ? service.selectedBranch
                        : 'CSE',
                    items: _branches
                        .map((b) => DropdownMenuItem(
                              value: b,
                              child: Text(b, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedDayIndex = null);
                        service.updateMatrix(branch: v);
                      }
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      filled: true,
                      fillColor: card,
                      labelText: 'Branch',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: border),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: service.selectedSemester,
                    items: [1, 2, 3, 4, 5, 6, 7, 8]
                        .map(
                          (sem) => DropdownMenuItem(
                            value: sem,
                            child: Text('Sem $sem', overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedDayIndex = null);
                        service.updateMatrix(semester: v);
                      }
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      filled: true,
                      fillColor: card,
                      labelText: 'Semester',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: border),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _batches.contains(service.selectedBatch)
                        ? service.selectedBatch
                        : 'All',
                    items: _batches
                        .map(
                          (b) => DropdownMenuItem(
                            value: b,
                            child: Text(b == 'All' ? 'All Batch' : b,
                                overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedDayIndex = null);
                        service.updateMatrix(batch: v);
                      }
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      filled: true,
                      fillColor: card,
                      labelText: 'Batch',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: border),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Mobile Student Info Strip + 1-Tap Hub Sheet Trigger
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _activeTab = 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: _activeTab == 12
                            ? const Color(0xFF6366F1).withValues(alpha: 0.14)
                            : card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _activeTab == 12 ? const Color(0xFF6366F1) : border,
                        ),
                      ),
                      child: Row(
                        children: [
                          _QuickStudentAvatar(
                            service: service,
                            avatarUrl: user?.avatarUrl ??
                                service.studentProfile?.avatarUrl,
                            name: user?.fullName ?? 'A',
                            bgColor: AppColors.pastelPeriwinkle(context),
                            textColor: textMain,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.fullName ?? 'Student Info',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: textMain,
                                  ),
                                ),
                                Text(
                                  '${user?.rollNumber ?? service.selectedBranch} · View Info Details',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 10, color: textMuted),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 17, color: textMuted),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: openHubDirectorySheet,
                  icon: const Icon(Icons.grid_view_rounded, size: 16),
                  label: const Text('All Hub', style: TextStyle(fontSize: 12)),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Primary 3-Chip Section Switcher (preserves core academic tabs)
            Row(
              children: [
                Expanded(
                  child: _AcademicTabChip(
                    label: 'Schedule',
                    selected: _activeTab == 0,
                    onTap: () => setState(() => _activeTab = 0),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AcademicTabChip(
                    label: 'Attendance (${service.attendance.length})',
                    selected: _activeTab == 1,
                    onTap: () => setState(() => _activeTab = 1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AcademicTabChip(
                    label: 'Notices (${service.notices.length})',
                    selected: _activeTab == 2,
                    onTap: () => setState(() => _activeTab = 2),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Full University Hub Pill Bar
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: extendedTabs.map((tab) {
                  final selected = _activeTab == tab.idx;
                  final activeColor = AppColors.pastelHighlightInk(context);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _activeTab = tab.idx),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? activeColor : card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected ? activeColor : border,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              tab.icon,
                              size: 14,
                              color: selected ? Colors.white : textMuted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tab.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: selected ? Colors.white : textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 14),

            // Inline error banner when the latest academic API sync fails.
            if (service.errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  service.errorMessage!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ),

            // Show a centered spinner while fetching, otherwise render the selected tab's content.
            if (service.isLoading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            // Tab 0: Weekly Timetable & Class Load
            else if (_activeTab == 0) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Weekly Class Load',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if ((user?.role ?? '').toUpperCase() == 'ADMIN')
                        OutlinedButton.icon(
                          onPressed: () =>
                              showUploadTimetablePdfDialog(context, service),
                          icon: const Icon(Icons.upload_file_rounded, size: 15),
                          label: const Text('PDF Sync',
                              style: TextStyle(fontSize: 12)),
                        ),
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            showAddTimetableSlotDialog(context, service),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Add Slot',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Weekly bar chart + horizontal day chips let the student inspect any weekday's slots.
              if (days.isNotEmpty) ...[
                if (days.length > 1)
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: border),
                    ),
                    child: HatchedBarChart(
                      height: 128,
                      selectedIndex: effectiveDayIndex,
                      activeColor: const Color(0xFFB388FF),
                      entries: days
                          .map((d) => HatchedBarEntry(
                                label: d.day.substring(0, d.day.length >= 3 ? 3 : d.day.length),
                                value: d.slots.length.toDouble(),
                                tooltipText: '${d.slots.length} cls',
                              ))
                          .toList(),
                      onSelect: (i) => setState(() => _selectedDayIndex = i),
                    ),
                  ),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: days.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final day = days[idx];
                      final selected = idx == effectiveDayIndex;
                      return ChoiceChip(
                        label: Text(day.isToday ? '${day.day} • Today' : day.day),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedDayIndex = idx),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 12),
              // Empty fallback when the selected day has no classes, else render slot cards.
              if (activeDay == null || activeDay.slots.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border),
                  ),
                  child: Center(
                    child: Text(
                      'No classes scheduled for this day.',
                      style: TextStyle(color: textMuted),
                    ),
                  ),
                )
              else
                ...activeDay.slots.map(
                  (slot) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      // Highlight practical/lab sessions in pastel mint to distinguish them from lectures.
                      color: slot.type.toLowerCase().contains('practical')
                          ? AppColors.pastelMint(context)
                          : card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: slot.type.toLowerCase().contains('practical')
                                    ? (isDark
                                        ? Colors.white.withValues(alpha: 0.14)
                                        : Colors.white.withValues(alpha: 0.85))
                                    : AppColors.pastelPeriwinkle(context),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                slot.type,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: textMain,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${slot.startTime} – ${slot.endTime}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: textMuted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          slot.subjectName,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${slot.room} • ${slot.faculty}',
                          style: TextStyle(
                            fontSize: 12,
                            color: textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            // Tab 1: Course Attendance Tracker & 75% Statutory Status
            ] else if (_activeTab == 1) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Statutory 75% Attendance',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        showAdjustAttendanceDialog(context, service),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Track Subject',
                        style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Interactive spline chart plotting attendance % across up to 8 courses against the 75% line.
              if (service.attendance.isNotEmpty) ...[
                InteractiveSplineChart(
                  title: 'Attendance Trajectory by Course',
                  subtitle: 'Drag or tap across courses · 75% statutory benchmark',
                  accentColor: const Color(0xFF6366F1),
                  thresholdValue: 75,
                  thresholdLabel: '75% Min',
                  maxValueOverride: 100,
                  height: 158,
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
                const SizedBox(height: 10),
              ],
              // Aggregate 75% statutory compliance summary banner.
              if (service.attendance.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isWarning
                        ? AppColors.pastelApricot(context)
                        : AppColors.pastelMint(context),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isWarning
                          ? AppColors.warning.withValues(alpha: 0.45)
                          : AppColors.success.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isWarning
                            ? Icons.warning_amber_rounded
                            : Icons.verified_rounded,
                        size: 20,
                        color: isWarning ? AppColors.warning : AppColors.success,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Aggregate $overallAttendance% · ${service.attendance.where((a) => a.isBelowStatutory75).length} below 75%',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: textMain,
                              ),
                            ),
                            Text(
                              isWarning
                                  ? 'Attend upcoming lectures cleanly to restore 75% safe status'
                                  : 'Meeting university 75% statutory requirement',
                              style: TextStyle(fontSize: 11, color: textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              // Empty attendance fallback or per-course cards with one-tap Present/Missed logging.
              if (service.attendance.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border),
                  ),
                  child: Center(
                    child: Text(
                      'No attendance records synced yet.',
                      style: TextStyle(color: textMuted),
                    ),
                  ),
                )
              else
                ...service.attendance.map((sub) {
                  final below75 = sub.isBelowStatutory75;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: below75 ? AppColors.pastelApricot(context) : card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: below75 ? AppColors.warning : border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                sub.subject,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: textMain,
                                ),
                              ),
                            ),
                            Text(
                              '${sub.attendancePct}%',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: below75
                                    ? AppColors.warning
                                    : AppColors.success,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Adjust numbers',
                              icon: Icon(Icons.edit_outlined,
                                  size: 18, color: textMuted),
                              onPressed: () => showAdjustAttendanceDialog(
                                context,
                                service,
                                existing: sub,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          below75 && sub.classesNeededFor75 > 0
                              ? '${sub.attended}/${sub.totalClasses} classes • Attend next ${sub.classesNeededFor75} for 75%'
                              : '${sub.attended}/${sub.totalClasses} classes attended',
                          style: TextStyle(
                            fontSize: 12,
                            color: below75 ? AppColors.warning : textMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: (sub.attendancePct.clamp(0, 100)) / 100,
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: Colors.black.withValues(alpha: 0.08),
                          color:
                              below75 ? AppColors.warning : AppColors.success,
                        ),
                        const SizedBox(height: 10),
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
                            const SizedBox(width: 8),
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
                }),
            // Tab 2: Campus Notices, Gmail Sync & WhatsApp Group Importer
            ] else if (_activeTab == 2) ...[
              // Header card with 30-day Gmail circular sync and WhatsApp group import triggers.
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.pastelSky(context),
                      AppColors.pastelPeriwinkle(context).withValues(alpha: 0.45),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : Colors.white.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.mark_email_read_outlined,
                              size: 20, color: textMain),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                service.gmailConnected
                                    ? 'Gmail Synced (${service.gmailEmail ?? 'Connected'})'
                                    : 'Campus Gmail Inbox Sync',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: textMain,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                service.lastSyncStatus ??
                                    'Scan official college circulars directly into Notices & Datesheets',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            final msg = await service.runGmailInboxSync();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                          },
                          icon: const Icon(Icons.sync_rounded, size: 16),
                          label: const Text('Sync 30d'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              showWhatsAppGroupImportDialog(context, service),
                          icon: const Icon(Icons.forum_outlined, size: 15),
                          label: const Text('WhatsApp'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Empty notices fallback or list of circular cards with attachment badges.
              if (service.notices.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border),
                  ),
                  child: Center(
                    child: Text(
                      'No campus notices published yet.',
                      style: TextStyle(color: textMuted),
                    ),
                  ),
                )
              else
                ...service.notices.map(
                  (notice) {
                    // Combine legacy single attachment with the multi-attachment JSON list.
                    final allFiles = <({String name, String url})>[
                      if (notice.attachmentUrl != null &&
                          notice.attachmentUrl!.isNotEmpty)
                        (
                          name: notice.attachmentName ?? 'Attachment PDF',
                          url: notice.attachmentUrl!,
                        ),
                      for (final att in notice.attachmentsJson)
                        (name: att.name, url: att.url),
                    ];
                    return InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => _openNoticeReaderSheet(context, service, notice, allFiles),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: notice.isImportant
                              ? AppColors.pastelBlush(context)
                              : card,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: notice.isImportant
                                ? const Color(0xFFFCA5A5)
                                : border,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.03),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.14)
                                        : Colors.white.withValues(alpha: 0.9),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    notice.isImportant
                                        ? 'Important · ${notice.category}'
                                        : notice.category,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: notice.isImportant
                                          ? AppColors.error
                                          : AppColors.pastelHighlightInk(context),
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  notice.dateStr,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              cleanAcademicMessageText(notice.title),
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                height: 1.25,
                                color: textMain,
                              ),
                            ),
                            if ((notice.sender ?? '').isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'From: ${cleanAcademicMessageText(notice.sender)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.pastelHighlightInk(context),
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              cleanAcademicMessageText(notice.summary),
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.45,
                                color: textMuted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  'Tap to read formatted circular →',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.pastelHighlightInk(context),
                                  ),
                                ),
                              ],
                            ),
                            if (allFiles.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: allFiles
                                    .map(
                                      (f) => OutlinedButton.icon(
                                        onPressed: () async {
                                          final resolved = await service
                                              .buildAuthorizedFileUrl(f.url);
                                          if (!context.mounted) return;
                                          await openExternalUrlSafely(
                                              context, resolved);
                                        },
                                        icon: const Icon(
                                            Icons.picture_as_pdf_rounded,
                                            size: 15),
                                        label: Text(
                                          f.name,
                                          style: const TextStyle(fontSize: 11.5),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
            // Tabs 3-14: Delegate specialized hub sections to dedicated feature widgets.
            ] else if (_activeTab == 3)
              TasksSection(service: service)
            else if (_activeTab == 4)
              AssignmentsSection(service: service)
            else if (_activeTab == 5)
              ExamsAndPracticalsSection(service: service, initialSubTab: 0)
            else if (_activeTab == 14)
              ExamsAndPracticalsSection(service: service, initialSubTab: 1)
            else if (_activeTab == 6)
              NotesAndForumSection(service: service)
            else if (_activeTab == 7)
              EventsSection(service: service)
            else if (_activeTab == 8)
              CampusDeskSection(service: service)
            else if (_activeTab == 9)
              AcademicOverviewHubView(
                service: service,
                user: user,
                onSelectTab: (idx) => setState(() => _activeTab = idx),
              )
            else if (_activeTab == 10)
              AcademicCalendarView(service: service)
            else if (_activeTab == 11)
              AcademicSubjectsView(service: service)
            else if (_activeTab == 12)
              AcademicStudentProfileView(service: service)
            else
              AcademicMcpSyncView(service: service),
          ],
        ),
    );

    // Responsive split layout: 264px navigation rail + main content on desktop (width >= 900);
    // single scrollable column on smaller mobile/tablet screens.
    final desktopBody = isDesktop
        ? Row(
            children: [
              // Fixed-width left sidebar rail grouping workspace links and the student profile footer.
              Container(
                width: 264,
                decoration: BoxDecoration(
                  color: card,
                  border: Border(right: BorderSide(color: border)),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.pastelPeriwinkle(context),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: border),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.school_rounded,
                              size: 18,
                              color: AppColors.pastelHighlightInk(context),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Academic Hub',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: textMain,
                                    ),
                                  ),
                                  Text(
                                    '${service.selectedBranch} · Sem ${service.selectedSemester}',
                                    style: TextStyle(fontSize: 10.5, color: textMuted),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Quick Add',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.add_circle_outline_rounded,
                                size: 19,
                                color: textMain,
                              ),
                              onPressed: () => _openQuickCreateMenu(service),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                        children: [
                          for (final group in [
                            (
                              header: 'CORE WORKSPACE',
                              items: [
                                (idx: 9, label: 'Dashboard', icon: Icons.dashboard_customize_outlined),
                                (idx: 0, label: 'Timetable', icon: Icons.calendar_today_outlined),
                                (idx: 10, label: 'Calendar', icon: Icons.event_note_outlined),
                                (idx: 11, label: 'Subjects', icon: Icons.menu_book_outlined),
                              ],
                            ),
                            (
                              header: 'COURSEWORK & EXAMS',
                              items: [
                                (idx: 6, label: 'Lecture Drive', icon: Icons.folder_copy_outlined),
                                (idx: 4, label: 'Assignments (${service.assignments.length})', icon: Icons.assignment_outlined),
                                (idx: 14, label: 'Practicals (${service.practicals.length})', icon: Icons.science_outlined),
                                (idx: 5, label: 'Exams (${service.exams.length})', icon: Icons.school_outlined),
                                (idx: 1, label: 'Attendance (${service.attendance.length})', icon: Icons.verified_user_outlined),
                                (idx: 3, label: 'Tasks (${service.tasks.where((t) => !t.isCompleted).length})', icon: Icons.task_alt_rounded),
                              ],
                            ),
                            (
                              header: 'CAMPUS & IDENTITY',
                              items: [
                                (idx: 2, label: 'Notices (${service.notices.length})', icon: Icons.campaign_outlined),
                                (idx: 7, label: 'Events (${service.events.length})', icon: Icons.celebration_outlined),
                                (idx: 8, label: 'Resources', icon: Icons.support_agent_outlined),
                                (idx: 13, label: 'MCP & Plugins', icon: Icons.hub_outlined),
                                (idx: 12, label: 'Info & Profile', icon: Icons.badge_outlined),
                              ],
                            ),
                          ]) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 10, 10, 5),
                              child: Text(
                                group.header,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: textMuted,
                                ),
                              ),
                            ),
                            for (final railItem in group.items)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: ListTile(
                                    dense: true,
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    selected: _activeTab == railItem.idx,
                                    selectedTileColor: AppColors.pastelHighlightInk(context)
                                        .withValues(alpha: 0.14),
                                    leading: Icon(
                                      railItem.icon,
                                      size: 17,
                                      color: _activeTab == railItem.idx
                                          ? AppColors.pastelHighlightInk(context)
                                          : textMuted,
                                    ),
                                    title: Text(
                                      railItem.label,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: _activeTab == railItem.idx
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: textMain,
                                      ),
                                    ),
                                    onTap: () => setState(() => _activeTab = railItem.idx),
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                    // Bottom student identity card linking directly to Info & Profile (tab 12).
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(() => _activeTab = 12),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _activeTab == 12
                                ? AppColors.pastelPeriwinkle(context)
                                : (isDark
                                    ? const Color(0xFF141B2D)
                                    : const Color(0xFFF8FAFC)),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 15,
                                backgroundColor: AppColors.pastelHighlightInk(context),
                                child: Text(
                                  (user?.fullName.isNotEmpty == true
                                          ? user!.fullName[0]
                                          : 'A')
                                      .toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user?.fullName ?? 'Student Info',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: textMain,
                                      ),
                                    ),
                                    Text(
                                      user?.rollNumber ?? '${service.selectedBranch} · Sem ${service.selectedSemester}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 10, color: textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, size: 17, color: textMuted),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: content),
            ],
          )
        : content;

    // Embedded mode skips the Scaffold so parent shell navigation owns the app bar.
    if (widget.embedded) return desktopBody;

    // Standalone mode wraps the workspace in a Scaffold with Quick Add and Post Notice actions.
    return Scaffold(
      backgroundColor: AppColors.bg(context),
      appBar: AppBar(
        backgroundColor: AppColors.bg(context),
        foregroundColor: textMain,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Campus Academics',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Quick Add',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _openQuickCreateMenu(service),
          ),
          IconButton(
            tooltip: 'Post notice',
            icon: const Icon(Icons.campaign_outlined),
            onPressed: () => showCreateNoticeDialog(
              context,
              service,
              onSuccess: () => setState(() => _activeTab = 2),
            ),
          ),
        ],
      ),
      body: desktopBody,
    );
  }
}

/// Compact stat pill displayed inside the attendance hero card (e.g. today's classes).
class _AcademicHeroStat extends StatelessWidget {
  /// Short title above the stat value.
  final String label;

  /// Primary metric text shown inside the tile.
  final String value;

  /// Creates an `_AcademicHeroStat` tile.
  const _AcademicHeroStat({required this.label, required this.value});

  /// Builds the translucent pastel-overlay metric card.
  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.textMuted(context),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: AppColors.textMain(context),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Primary pill chip used to toggle Schedule, Attendance, and Notices tabs.
class _AcademicTabChip extends StatelessWidget {
  /// Display label shown inside the chip.
  final String label;

  /// Whether this tab is currently active.
  final bool selected;

  /// Callback invoked when the user taps the chip.
  final VoidCallback onTap;

  /// Creates an `_AcademicTabChip`.
  const _AcademicTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// Builds the selectable chip container with active highlight styling.
  @override
  Widget build(BuildContext context) {
    final activeColor = AppColors.pastelHighlightInk(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? activeColor : AppColors.card(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? activeColor : AppColors.cardBorder(context),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textMain(context),
          ),
        ),
      ),
    );
  }
}

/// Compact circular student avatar for the mobile profile strip, supporting
/// empty initials fallback, inline base64 data URIs, and authorized network URLs.
class _QuickStudentAvatar extends StatelessWidget {
  /// Academics service used to authorize protected avatar URLs.
  final AcademicsService service;

  /// Optional avatar URL or base64 `data:` URI.
  final String? avatarUrl;

  /// Student display name used to generate the fallback initial letter.
  final String name;

  /// Background color for the fallback initial circle.
  final Color bgColor;

  /// Text color for the fallback initial letter.
  final Color textColor;

  /// Creates a `_QuickStudentAvatar`.
  const _QuickStudentAvatar({
    required this.service,
    required this.avatarUrl,
    required this.name,
    required this.bgColor,
    required this.textColor,
  });

  /// Renders a circular monogram fallback when no valid avatar image is available.
  Widget _fallback() => CircleAvatar(
        radius: 13,
        backgroundColor: bgColor,
        child: Text(
          (name.isNotEmpty ? name[0] : 'A').toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
      );

  /// Resolves the avatar from base64 bytes or an authorized network image, falling back cleanly on failure.
  @override
  Widget build(BuildContext context) {
    final clean = (avatarUrl ?? '').trim();
    if (clean.isEmpty) return _fallback();
    // Handle inline data URIs directly without making a network request.
    if (clean.startsWith('data:')) {
      final comma = clean.indexOf(',');
      if (comma > 0) {
        try {
          final bytes = base64Decode(clean.substring(comma + 1));
          return ClipOval(
            child: Image.memory(
              bytes,
              width: 26,
              height: 26,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _fallback(),
            ),
          );
        } catch (_) {
          // Malformed base64 payload falls back to the initial avatar.
          return _fallback();
        }
      }
      return _fallback();
    }

    // Resolve signed/authorized file URL before rendering the remote image.
    return FutureBuilder<String>(
      future: service.buildAuthorizedFileUrl(clean),
      builder: (context, snap) {
        final resolved = snap.data;
        if (resolved == null || resolved.isEmpty) return _fallback();
        return ClipOval(
          child: Image.network(
            resolved,
            width: 26,
            height: 26,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fallback(),
          ),
        );
      },
    );
  }
}

/// Opens a draggable bottom sheet displaying the full formatted circular text and PDF attachments.
void _openNoticeReaderSheet(
  BuildContext context,
  AcademicsService service,
  CampusNoticeModel notice,
  List<({String name, String url})> files,
) {
  final textMain = AppColors.textMain(context);
  final textMuted = AppColors.textMuted(context);
  final card = AppColors.card(context);

  // Use a scrollable draggable sheet so long notices and attachment lists remain easy to read.
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollCtrl) => SafeArea(
        child: ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          children: [
            // Drag handle indicator.
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder(ctx),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.pastelPeriwinkle(ctx),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    notice.category,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.pastelHighlightInk(ctx),
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  notice.dateStr,
                  style: TextStyle(fontSize: 11.5, color: textMuted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              cleanAcademicMessageText(notice.title),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                height: 1.25,
                color: textMain,
              ),
            ),
            if ((notice.sender ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'From: ${cleanAcademicMessageText(notice.sender)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textMuted,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.bg(ctx),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.cardBorder(ctx)),
              ),
              child: SelectableText(
                cleanAcademicMessageText(notice.summary),
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.55,
                  color: textMain,
                ),
              ),
            ),
            if (files.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Attachments',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: textMain,
                ),
              ),
              const SizedBox(height: 8),
              ...files.map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      final resolved =
                          await service.buildAuthorizedFileUrl(f.url);
                      if (!ctx.mounted) return;
                      await openExternalUrlSafely(ctx, resolved);
                    },
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                    label: Text(f.name),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
