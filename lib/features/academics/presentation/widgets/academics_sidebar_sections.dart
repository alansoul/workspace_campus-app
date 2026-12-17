// ============================================================================
// academics_sidebar_sections.dart
// Purpose: Sidebar-linked academic views including the Overview Hub Bento,
//   Student Profile, Subjects Catalog, Academic Calendar, and MCP Connectors.
// Role in app: Rendered when the user selects sidebar/drawer views inside the
//   Academics feature, consuming `AcademicsService` and `authControllerProvider`.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../copilot/presentation/screens/atlas_copilot_screen.dart';
import '../../data/models/academics_models.dart';
import '../../data/services/academics_service.dart';
import 'academic_calendar_and_exams_widgets.dart';
import 'student_profile_full_view.dart';

/// Academic Hub Overview Bento — Clean summary + quick-launch tiles
class AcademicOverviewHubView extends StatelessWidget {
  /// Creates an `AcademicOverviewHubView` that dispatches tab jumps via `onSelectTab`.
  const AcademicOverviewHubView({
    super.key,
    required this.service,
    required this.user,
    required this.onSelectTab,
  });

  final AcademicsService service;
  final UserModel? user;
  final ValueChanged<int> onSelectTab;

  /// Builds the command overview header, 2x2 KPI bento grid, profile card, quick chips, and AI banner.
  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    // Pick today's timetable entry (falling back to the first day) and compute live KPI metrics.
    final today = service.timetable.cast<dynamic>().firstWhere(
          (d) => d.isToday == true,
          orElse: () => service.timetable.isNotEmpty ? service.timetable.first : null,
        );
    final todaySlots = today?.slots as List<dynamic>? ?? const [];
    final pendingTasks = service.tasks.where((t) => !t.isCompleted).length;
    final avgAttendance = service.attendance.isEmpty
        ? 0
        : (service.attendance.fold<int>(0, (s, a) => s + a.attendancePct) /
                service.attendance.length)
            .round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Editorial Pulse Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.pastelPeriwinkle(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.hub_rounded,
                  size: 18,
                  color: AppColors.pastelHighlightInk(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Academic Command Overview',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                    Text(
                      '${service.selectedBranch} · Sem ${service.selectedSemester} · Live synced metrics',
                      style: TextStyle(fontSize: 11, color: textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 2x2 Academic Hub KPI Bento Grid
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.48,
          children: [
            _HubKpiCard(
              title: 'Classes Today',
              value: '${todaySlots.length}',
              subtitle: service.roomNo,
              bg: AppColors.pastelPeriwinkle(context),
              icon: Icons.calendar_today_rounded,
              textMain: textMain,
              textMuted: textMuted,
              onTap: () => onSelectTab(0),
            ),
            _HubKpiCard(
              title: 'Avg Attendance',
              value: '$avgAttendance%',
              subtitle: service.attendance.isEmpty
                  ? 'No logs yet'
                  : (avgAttendance < 75
                      ? 'Below 75% goal'
                      : '75% safe threshold'),
              // Highlight attendance in mint when >= 75% (or empty), otherwise warn in apricot.
              bg: service.attendance.isEmpty || avgAttendance >= 75
                  ? AppColors.pastelMint(context)
                  : AppColors.pastelApricot(context),
              icon: Icons.verified_user_outlined,
              textMain: textMain,
              textMuted: textMuted,
              onTap: () => onSelectTab(1),
            ),
            _HubKpiCard(
              title: 'Due Tasks & Lab',
              value: '${pendingTasks + service.assignments.length}',
              subtitle: '${service.exams.length} upcoming exams',
              bg: AppColors.pastelBlush(context),
              icon: Icons.task_alt_rounded,
              textMain: textMain,
              textMuted: textMuted,
              onTap: () => onSelectTab(3),
            ),
            _HubKpiCard(
              title: 'Drive & Notices',
              value: '${service.notes.length + service.notices.length}',
              subtitle: '${service.notes.length} notes · ${service.notices.length} alerts',
              bg: AppColors.pastelSky(context),
              icon: Icons.folder_open_rounded,
              textMain: textMain,
              textMuted: textMuted,
              onTap: () => onSelectTab(6),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // Student Quick Identity & Profile Card inside Academic Hub
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: isDark
                    ? const Color(0xFF312E81)
                    : const Color(0xFFE0E7FF),
                child: Text(
                  (user?.fullName.isNotEmpty == true
                          ? user!.fullName[0]
                          : 'A')
                      .toUpperCase(),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF4338CA),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.fullName ?? 'Student Workspace',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${service.selectedBranch} · Sem ${service.selectedSemester}'
                      '${user?.rollNumber != null ? ' · ${user!.rollNumber}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                onPressed: () => onSelectTab(12),
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: const Text('Info Details', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Quick-Jump Matrix Bento Row (Exams / Events / Desk / Calendar)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _MiniHubChip(
              label: 'Exams (${service.exams.length})',
              icon: Icons.school_rounded,
              onTap: () => onSelectTab(5),
            ),
            _MiniHubChip(
              label: 'Calendar',
              icon: Icons.event_note_rounded,
              onTap: () => onSelectTab(10),
            ),
            _MiniHubChip(
              label: 'Events (${service.events.length})',
              icon: Icons.celebration_rounded,
              onTap: () => onSelectTab(7),
            ),
            _MiniHubChip(
              label: 'Campus Desk',
              icon: Icons.support_agent_rounded,
              onTap: () => onSelectTab(8),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // Ask Atlas AI Banner
        InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AtlasCopilotScreen()),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF1E1B4B), Color(0xFF3B0764)]
                    : const [Color(0xFF4F46E5), Color(0xFF7C3AED)],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6366F1).withValues(alpha: isDark ? 0.25 : 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Row(
              children: [
                Icon(Icons.auto_awesome, color: Colors.white, size: 22),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Open Atlas AI Academic Copilot',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '56+ animations • Calculates attendance buffer & exam strategy',
                        style: TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Interactive pastel metric card used inside the 2x2 Academic Hub KPI grid.
class _HubKpiCard extends StatelessWidget {
  /// Creates a `_HubKpiCard` with a metric `title`, `value`, `subtitle`, and tap callback.
  const _HubKpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.bg,
    required this.icon,
    required this.textMain,
    required this.textMuted,
    required this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final Color bg;
  final IconData icon;
  final Color textMain;
  final Color textMuted;
  final VoidCallback onTap;

  /// Builds the rounded pastel KPI card with header icon, prominent metric value, and subtitle.
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      // Metric surface tinted with the supplied pastel background color.
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppColors.cardBorder(context).withValues(alpha: 0.7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: textMuted,
                    ),
                  ),
                ),
                Icon(icon, size: 17, color: textMain.withValues(alpha: 0.7)),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: textMain,
                height: 1.0,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact quick-jump pill button used in the Academic Hub navigation matrix.
class _MiniHubChip extends StatelessWidget {
  /// Creates a `_MiniHubChip` with `icon`, `label`, and tap handler `onTap`.
  const _MiniHubChip({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  /// Builds the compact bordered navigation pill.
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      // Outlined chip container for jumping to secondary academic tabs.
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.cardBorder(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.pastelHighlightInk(context)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textMain(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Complete Student Info Details & DB-Synced Profile View inside Academics
class AcademicStudentProfileView extends ConsumerStatefulWidget {
  /// Creates an `AcademicStudentProfileView` backed by `service`.
  const AcademicStudentProfileView({super.key, required this.service});
  final AcademicsService service;

  /// Creates the Riverpod-aware state linking student profile updates with `authControllerProvider`.
  @override
  ConsumerState<AcademicStudentProfileView> createState() =>
      _AcademicStudentProfileViewState();
}

/// State for `AcademicStudentProfileView` that reads the signed-in user and syncs avatar changes.
class _AcademicStudentProfileViewState
    extends ConsumerState<AcademicStudentProfileView> {
  /// Builds `StudentProfileFullView` while guarding Riverpod reads during widget tests.
  @override
  Widget build(BuildContext context) {
    // Avoid reading un-overridden Riverpod providers when mounted in isolated widget tests.
    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    final user = (!isTestBinding || ref.exists(authControllerProvider))
        ? ref.watch(authControllerProvider).value
        : null;
    return StudentProfileFullView(
      service: widget.service,
      fallbackUser: user,
      onAvatarSynced: (avatarUrl) {
        // Keep the global auth user avatar in sync after a profile upload.
        if (!isTestBinding || ref.exists(authControllerProvider)) {
          ref.read(authControllerProvider.notifier).setAvatarUrl(avatarUrl);
        }
      },
    );
  }
}

/// Subjects Catalog synced dynamically from SubjectCatalog + timetable + attendance
class AcademicSubjectsView extends StatelessWidget {
  /// Creates an `AcademicSubjectsView` backed by `service`.
  const AcademicSubjectsView({super.key, required this.service});
  final AcademicsService service;

  /// Shows a modal dialog to create and persist a new subject in the catalog.
  Future<void> _showAddSubjectDialog(BuildContext context) async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final facultyCtrl = TextEditingController();
    final roomCtrl = TextEditingController();
    final creditsCtrl = TextEditingController(text: '4');
    final hoursCtrl = TextEditingController(text: '4');
    bool saving = false;

    // Present stateful dialog so the Save button disables while saving or when name is empty.
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Add Subject to Catalog',
              style: TextStyle(fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: codeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Course Code (e.g. CS301)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Subject Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: facultyCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Faculty Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: roomCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Room',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: creditsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Credits',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: hoursCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Hrs/Wk',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving || nameCtrl.text.trim().isEmpty
                  ? null
                  : () async {
                      setModalState(() => saving = true);
                      // Derive a fallback course code from the first word if the user left code blank.
                      final err = await service.createSubject(
                        code: codeCtrl.text.trim().isEmpty
                            ? nameCtrl.text.trim().split(' ').first.toUpperCase()
                            : codeCtrl.text.trim(),
                        name: nameCtrl.text.trim(),
                        faculty: facultyCtrl.text.trim(),
                        room: roomCtrl.text.trim(),
                        credits: int.tryParse(creditsCtrl.text.trim()) ?? 4,
                        weeklyHours: int.tryParse(hoursCtrl.text.trim()) ?? 4,
                      );
                      // Ensure dialog context is still mounted before closing and showing feedback.
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(err ?? 'Subject saved to database.')),
                      );
                    },
              child: Text(saving ? 'Saving...' : 'Save Subject'),
            ),
          ],
        ),
      ),
    );
    codeCtrl.dispose();
    nameCtrl.dispose();
    facultyCtrl.dispose();
    roomCtrl.dispose();
    creditsCtrl.dispose();
    hoursCtrl.dispose();
  }

  /// Builds the unified subjects catalog view merged from catalog, timetable, and attendance records.
  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    // Build a lookup map of attendance percentages keyed by lowercased subject name.
    final attMap = <String, int>{};
    for (final a in service.attendance) {
      attMap[a.subject.toLowerCase()] = a.attendancePct;
    }

    // Unified list merging DB catalog entries, timetable classes, and attendance subjects.
    final merged = <({
      String? id,
      String code,
      String name,
      String faculty,
      int slotsPerWeek,
      int credits,
      int? att,
      int notesCount,
      int assignmentsCount,
    })>[];

    // Step 1: Add explicit SubjectCatalog records first and record seen names to avoid duplicates.
    final seenNames = <String>{};
    for (final cat in service.subjectsCatalog) {
      seenNames.add(cat.name.toLowerCase());
      merged.add((
        id: cat.id,
        code: cat.code,
        name: cat.name,
        faculty: cat.faculty,
        slotsPerWeek: cat.weeklyHours,
        credits: cat.credits,
        att: cat.attendancePct ?? attMap[cat.name.toLowerCase()],
        notesCount: cat.notesCount,
        assignmentsCount: cat.assignmentsCount,
      ));
    }

    // Step 2: Aggregate timetable slots for subjects not already in the formal catalog.
    final ttMap = <String, ({String name, int slotsPerWeek, String faculty})>{};
    for (final day in service.timetable) {
      for (final slot in day.slots) {
        if (seenNames.contains(slot.subjectName.toLowerCase())) continue;
        final cur = ttMap[slot.subjectName];
        ttMap[slot.subjectName] = (
          name: slot.subjectName,
          slotsPerWeek: (cur?.slotsPerWeek ?? 0) + 1,
          faculty: slot.faculty,
        );
      }
    }
    for (final s in ttMap.values) {
      seenNames.add(s.name.toLowerCase());
      final code = s.name.split(' ').first.toUpperCase();
      merged.add((
        id: null,
        code: code,
        name: s.name,
        faculty: s.faculty,
        slotsPerWeek: s.slotsPerWeek,
        credits: computeIiitSubjectCredits(
          s.name,
          code: code,
          weeklyHours: s.slotsPerWeek,
        ),
        att: attMap[s.name.toLowerCase()],
        notesCount: service.notes
            .where((n) => n.subject.toLowerCase() == s.name.toLowerCase())
            .length,
        assignmentsCount: service.assignments
            .where((a) => a.subject.toLowerCase() == s.name.toLowerCase())
            .length,
      ));
    }
    // Step 3: Append any remaining attendance-only subjects not covered by catalog or timetable.
    for (final a in service.attendance) {
      if (seenNames.contains(a.subject.toLowerCase())) continue;
      final code = a.subject.split(' ').first.toUpperCase();
      merged.add((
        id: null,
        code: code,
        name: a.subject,
        faculty: 'Course Faculty',
        slotsPerWeek: 0,
        credits: computeIiitSubjectCredits(a.subject, code: code, weeklyHours: 3),
        att: a.attendancePct,
        notesCount: 0,
        assignmentsCount: 0,
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: AppColors.pastelPeriwinkle(context),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Icon(Icons.menu_book_rounded, size: 22, color: textMain),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Subjects Catalog (${merged.length})',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                    Text(
                      '${service.selectedBranch} · Sem ${service.selectedSemester} · Live PostgreSQL + timetable sync',
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showAddSubjectDialog(context),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
        // Show empty prompt or render merged subject cards with credits and attendance badges.
        if (merged.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border),
            ),
            child: Text(
              'No subjects found yet. Add subjects or sync your timetable.',
              style: TextStyle(color: textMuted),
            ),
          )
        else
          ...merged.map((s) {
            final safe = s.att == null || s.att! >= 75;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.pastelPeriwinkle(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      s.name.isNotEmpty ? s.name[0].toUpperCase() : 'S',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                s.name,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: textMain,
                                ),
                              ),
                            ),
                            if (s.code.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.pastelSky(context),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${s.code} · ${s.credits} cr',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: textMain,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${s.faculty} • ${s.slotsPerWeek} cls/wk • ${s.notesCount} notes • ${s.assignmentsCount} tasks',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  // Attendance badge tinted mint (>= 75% safe) or apricot (< 75% warning).
                  if (s.att != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: safe
                            ? AppColors.pastelMint(context)
                            : AppColors.pastelApricot(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${s.att}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: safe ? AppColors.success : AppColors.warning,
                        ),
                      ),
                    ),
                  // Delete button is shown only for persisted SubjectCatalog entries (`s.id != null`).
                  if (s.id != null)
                    IconButton(
                      tooltip: 'Remove subject',
                      icon: Icon(Icons.delete_outline_rounded,
                          size: 18, color: textMuted),
                      onPressed: () => service.deleteSubject(s.id!),
                    ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

/// Interactive Academic Calendar combining Timetable + Assignments + Practicals + Exams + Events
class AcademicCalendarView extends StatelessWidget {
  /// Creates an `AcademicCalendarView` backed by `service`.
  const AcademicCalendarView({super.key, required this.service});
  final AcademicsService service;

  /// Delegates rendering to `AcademicCalendarBoard`.
  @override
  Widget build(BuildContext context) {
    return AcademicCalendarBoard(service: service);
  }
}

/// MCP Connectors — Strictly Institutional Google Workspace (Gmail + Drive) & GitHub Education
class AcademicMcpSyncView extends StatefulWidget {
  /// Creates an `AcademicMcpSyncView` backed by `service`.
  const AcademicMcpSyncView({super.key, required this.service});
  final AcademicsService service;

  /// Creates mutable state tracking active Gmail and Drive sync operations.
  @override
  State<AcademicMcpSyncView> createState() => _AcademicMcpSyncViewState();
}

/// State for `AcademicMcpSyncView` holding loading flags for Gmail and Drive syncs.
class _AcademicMcpSyncViewState extends State<AcademicMcpSyncView> {
  bool _syncingMail = false;
  bool _syncingDrive = false;

  /// Builds the institutional domain banner and Gmail, Google Drive, and GitHub connector cards.
  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    // Format the allowed institutional email domain banner text.
    final domainLockLabel = service.expectedDomains.isNotEmpty
        ? 'Institutional Domain Match: @${service.expectedDomains.join(', @')}'
        : 'Institutional domain email verification enforced';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.pastelPeriwinkle(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Icon(Icons.verified_user_rounded,
                  size: 20, color: AppColors.pastelHighlightInk(context)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MCP & Institutional Connectors',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      domainLockLabel,
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 1. Gmail Campus Sync (30-Day Full Inbox Scan + PDF Attachment Downloader)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.pastelSky(context),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.isDark(context)
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.mark_email_read_outlined, color: textMain),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gmail Campus Sync',
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: textMain),
                        ),
                        Text(
                          service.gmailConnected
                              ? 'Connected: ${service.gmailEmail ?? 'University Mail'}'
                              : '30-day inbox scan + automatic PDF download into Exams, Notices & Events',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (service.lastSyncStatus != null) ...[
                const SizedBox(height: 8),
                Text(
                  service.lastSyncStatus!,
                  style: TextStyle(fontSize: 11, color: textMuted),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  // Offer OAuth connection when unlinked; otherwise show manual sync and disconnect actions.
                  if (!service.gmailConnected)
                    FilledButton.icon(
                      onPressed: () async {
                        final url = await service.getGmailConnectUrl();
                        if (!context.mounted) return;
                        // Surface an error snackbar if OAuth initialization failed.
                        if (url == null || url.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Could not initialize Gmail institutional OAuth.')),
                          );
                          return;
                        }
                        await openExternalUrlSafely(context, url);
                      },
                      icon: const Icon(Icons.link_rounded, size: 16),
                      label: const Text('Connect University Gmail'),
                    )
                  else ...[
                    FilledButton.icon(
                      onPressed: _syncingMail
                          ? null
                          : () async {
                              // Run 30-day inbox scan with loading spinner and snackbar feedback.
                              setState(() => _syncingMail = true);
                              final msg = await service.runGmailInboxSync();
                              if (mounted) setState(() => _syncingMail = false);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text(msg)));
                            },
                      icon: _syncingMail
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.sync_rounded, size: 16),
                      label: Text(_syncingMail
                          ? 'Scanning 30d + PDFs...'
                          : 'Sync 30-Day Mail & PDFs'),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        await service.disconnectGmail();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Gmail disconnected.')),
                        );
                      },
                      child: const Text('Disconnect'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Google Drive Academic Sync
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.pastelMint(context),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.isDark(context)
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.add_to_drive_rounded, color: textMain),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Google Drive Academic Sync',
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: textMain),
                        ),
                        Text(
                          service.driveConnected
                              ? 'Connected: ${service.driveEmail ?? 'University Drive'}'
                              : 'Indexes syllabi, lab manuals & lecture slides (university domain only)',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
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
                  // Offer Drive OAuth setup when disconnected, or index/disconnect actions when connected.
                  if (!service.driveConnected)
                    FilledButton.icon(
                      onPressed: () async {
                        final url = await service.getDriveConnectUrl();
                        if (!context.mounted) return;
                        if (url == null || url.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Could not initialize Google Drive institutional OAuth.')),
                          );
                          return;
                        }
                        await openExternalUrlSafely(context, url);
                      },
                      icon: const Icon(Icons.link_rounded, size: 16),
                      label: const Text('Connect University Drive'),
                    )
                  else ...[
                    FilledButton.icon(
                      onPressed: _syncingDrive
                          ? null
                          : () async {
                              // Trigger Drive indexing with spinner and clear flag only if still mounted.
                              setState(() => _syncingDrive = true);
                              final msg = await service.runDriveSync();
                              if (mounted) setState(() => _syncingDrive = false);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text(msg)));
                            },
                      icon: _syncingDrive
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.cloud_download_outlined, size: 16),
                      label: Text(_syncingDrive ? 'Indexing...' : 'Sync Drive Files'),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        await service.disconnectDrive();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Google Drive disconnected.')),
                        );
                      },
                      child: const Text('Disconnect'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. GitHub Education & PostgreSQL Sync Status
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.pastelApricot(context),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.code_rounded, color: textMain),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('GitHub Education & Portfolio',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: textMain)),
                    const SizedBox(height: 2),
                    Text(
                      (service.studentProfile?.socialLinksJson['github'] ?? '')
                              .toString()
                              .isNotEmpty
                          ? 'Linked: ${service.studentProfile!.socialLinksJson['github']}'
                          : 'Link your GitHub handle inside Info & Profile to sync repositories.',
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Re-fetch all academic and profile data from the backend.
              FilledButton.tonal(
                onPressed: service.fetchAll,
                child: const Text('Refresh'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
