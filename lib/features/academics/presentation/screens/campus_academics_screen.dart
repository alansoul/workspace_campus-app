import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/models/academics_models.dart';
import '../../data/services/academics_service.dart';

class CampusAcademicsScreen extends ConsumerStatefulWidget {
  const CampusAcademicsScreen({super.key});

  @override
  ConsumerState<CampusAcademicsScreen> createState() =>
      _CampusAcademicsScreenState();
}

class _CampusAcademicsScreenState extends ConsumerState<CampusAcademicsScreen> {
  static const _branches = ['CSE', 'ECE', 'DSAI', 'MECH'];

  int _activeTab = 0; // 0: Schedule, 1: Attendance, 2: Notices
  int _selectedDayIndex = 0;

  Future<void> _openCreateNoticeDialog(AcademicsService service) async {
    final titleCtrl = TextEditingController();
    final summaryCtrl = TextEditingController();
    String category = 'Academic';
    bool isImportant = false;
    bool saving = false;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Post Campus Notice',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Notice headline',
                    hintText: 'e.g. Lab Evaluation Schedule',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  items: const [
                    DropdownMenuItem(value: 'Academic', child: Text('Academic')),
                    DropdownMenuItem(value: 'Exam', child: Text('Exam')),
                    DropdownMenuItem(value: 'Event', child: Text('Event')),
                    DropdownMenuItem(value: 'Hostel', child: Text('Hostel')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => category = v);
                  },
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: summaryCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Details',
                    hintText: 'Dates, room number, and instructions...',
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isImportant,
                  onChanged: (v) => setDialogState(() => isImportant = v),
                  title: const Text('Mark as high priority', style: TextStyle(fontSize: 13)),
                ),
                if (err != null)
                  Text(err!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().isEmpty ||
                          summaryCtrl.text.trim().isEmpty) {
                        setDialogState(() => err = 'Enter headline and details.');
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      final error = await service.createNotice(
                        title: titleCtrl.text,
                        summary: summaryCtrl.text,
                        category: category,
                        isImportant: isImportant,
                      );
                      if (!ctx.mounted) return;
                      if (error == null) {
                        Navigator.of(ctx).pop();
                        setState(() => _activeTab = 2);
                      } else {
                        setDialogState(() {
                          saving = false;
                          err = error;
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Publish'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    summaryCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(academicsServiceProvider);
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
    final todayClasses = (todayIdx >= 0 ? days[todayIdx].slots.length : 0);

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      appBar: AppBar(
        backgroundColor: AppColors.card(context),
        foregroundColor: AppColors.textMain(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Campus Academics',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Post notice',
            icon: const Icon(Icons.campaign_outlined),
            onPressed: () => _openCreateNoticeDialog(service),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: service.fetchAll,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            // Bento Hero Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF312E81)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1E0F172A),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.school_rounded, color: Color(0xFF93C5FD), size: 16),
                      const SizedBox(width: 6),
                      Text(
                        '${service.selectedBranch} · Sem ${service.selectedSemester} · ${service.roomNo}',
                        style: const TextStyle(
                          color: Color(0xFFBFDBFE),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$overallAttendance%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isWarning
                                ? const Color(0x33F59E0B)
                                : const Color(0x3310B981),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            isWarning ? 'Below 75% goal' : '75% Statutory Safe',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isWarning
                                  ? const Color(0xFFFCD34D)
                                  : const Color(0xFF6EE7B7),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _AcademicHeroStat(
                          label: 'Classes Today',
                          value: '$todayClasses',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _AcademicHeroStat(
                          label: 'Tracked Courses',
                          value: '${service.attendance.length}',
                        ),
                      ),
                      const SizedBox(width: 10),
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

            // Matrix Controls (Branch & Semester)
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: service.selectedBranch,
                    items: _branches
                        .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) service.updateMatrix(branch: v);
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      labelText: 'Branch',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: service.selectedSemester,
                    items: [1, 2, 3, 4, 5, 6, 7, 8]
                        .map(
                          (sem) => DropdownMenuItem(
                            value: sem,
                            child: Text('Sem $sem'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) service.updateMatrix(semester: v);
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      labelText: 'Semester',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Section Switcher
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

            const SizedBox(height: 14),

            if (service.errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  service.errorMessage!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ),

            if (service.isLoading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_activeTab == 0) ...[
              if (days.isNotEmpty)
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
                        onSelected: (_) => setState(() => _selectedDayIndex = idx),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 12),
              if (activeDay == null || activeDay.slots.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Center(
                    child: Text(
                      'No classes scheduled for this day.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                ...activeDay.slots.map(
                  (slot) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: slot.type.toLowerCase().contains('practical')
                                    ? const Color(0xFFF3E8FF)
                                    : AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                slot.type,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: slot.type.toLowerCase().contains('practical')
                                      ? const Color(0xFF7E22CE)
                                      : AppColors.primary,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${slot.startTime} – ${slot.endTime}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          slot.subjectName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${slot.room} • ${slot.faculty}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ] else if (_activeTab == 1) ...[
              if (service.attendance.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Center(
                    child: Text(
                      'No attendance records synced yet.',
                      style: TextStyle(color: AppColors.textSecondary),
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
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: below75 ? AppColors.warning : AppColors.border,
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
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              '${sub.attendancePct}%',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: below75 ? AppColors.warning : AppColors.success,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          below75 && sub.classesNeededFor75 > 0
                              ? '${sub.attended}/${sub.totalClasses} classes • Attend next ${sub.classesNeededFor75} for 75%'
                              : '${sub.attended}/${sub.totalClasses} classes attended',
                          style: TextStyle(
                            fontSize: 12,
                            color: below75
                                ? AppColors.warning
                                : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: (sub.attendancePct.clamp(0, 100)) / 100,
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: AppColors.inputFill,
                          color: below75 ? AppColors.warning : AppColors.success,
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
            ] else ...[
              if (service.notices.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Center(
                    child: Text(
                      'No campus notices published yet.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                ...service.notices.map(
                  (notice) => Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: notice.isImportant
                            ? const Color(0xFFFCA5A5)
                            : AppColors.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: notice.isImportant
                                    ? const Color(0xFFFEF2F2)
                                    : AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                notice.isImportant ? 'Priority' : notice.category,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: notice.isImportant
                                      ? AppColors.error
                                      : AppColors.primary,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              notice.dateStr,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          notice.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          notice.summary,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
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

class _AcademicHeroStat extends StatelessWidget {
  final String label;
  final String value;

  const _AcademicHeroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _AcademicTabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _AcademicTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.secondary : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.secondary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
