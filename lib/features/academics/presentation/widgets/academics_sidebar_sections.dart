import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../copilot/presentation/screens/atlas_copilot_screen.dart';
import '../../data/services/academics_service.dart';

/// Academic Hub Overview Bento — Clean summary + quick-launch tiles
class AcademicOverviewHubView extends StatelessWidget {
  const AcademicOverviewHubView({
    super.key,
    required this.service,
    required this.user,
    required this.onSelectTab,
  });

  final AcademicsService service;
  final UserModel? user;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final today = service.timetable.cast<dynamic>().firstWhere(
          (d) => d.isToday == true,
          orElse: () => service.timetable.isNotEmpty ? service.timetable.first : null,
        );
    final todaySlots = today?.slots as List<dynamic>? ?? const [];
    final pendingTasks = service.tasks.where((t) => !t.isCompleted).length;
    final avgAttendance = service.attendance.isEmpty
        ? 85
        : (service.attendance.fold<int>(0, (s, a) => s + a.attendancePct) /
                service.attendance.length)
            .round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2x2 Academic Hub KPI Bento Grid
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.5,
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
              subtitle: avgAttendance < 75 ? 'Below 75% goal' : '75% safe threshold',
              bg: avgAttendance < 75
                  ? AppColors.pastelApricot(context)
                  : AppColors.pastelMint(context),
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
              subtitle: '${service.notes.length} notes • ${service.notices.length} alerts',
              bg: AppColors.pastelSky(context),
              icon: Icons.folder_open_rounded,
              textMain: textMain,
              textMuted: textMuted,
              onTap: () => onSelectTab(6),
            ),
          ],
        ),

        const SizedBox(height: 16),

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
                child: const Text('Info Details', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Ask Atlas AI Banner
        InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AtlasCopilotScreen()),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const [Color(0xFF1E1B4B), Color(0xFF311042)]
                    : const [Color(0xFF4F46E5), Color(0xFF9333EA)],
              ),
              borderRadius: BorderRadius.circular(22),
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

class _HubKpiCard extends StatelessWidget {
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

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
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

/// Complete Student Info Details & DB-Synced Profile View inside Academics
class AcademicStudentProfileView extends ConsumerStatefulWidget {
  const AcademicStudentProfileView({super.key, required this.service});
  final AcademicsService service;

  @override
  ConsumerState<AcademicStudentProfileView> createState() =>
      _AcademicStudentProfileViewState();
}

class _AcademicStudentProfileViewState
    extends ConsumerState<AcademicStudentProfileView> {
  bool _editing = false;
  bool _saving = false;
  late TextEditingController _nameCtrl;
  late TextEditingController _rollCtrl;
  late TextEditingController _cgpaCtrl;
  late TextEditingController _sectionCtrl;
  late TextEditingController _instEmailCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _bioCtrl;
  late TextEditingController _skillsCtrl;
  late TextEditingController _githubCtrl;
  late TextEditingController _linkedinCtrl;
  int _semester = 1;
  String _branch = 'CSE';

  @override
  void initState() {
    super.initState();
    final u = ref.read(authControllerProvider).value;
    _nameCtrl = TextEditingController(text: u?.fullName ?? '');
    _rollCtrl = TextEditingController(text: u?.rollNumber ?? '');
    _cgpaCtrl = TextEditingController(
      text: u?.cgpa != null ? u!.cgpa!.toStringAsFixed(2) : '',
    );
    _sectionCtrl = TextEditingController(text: u?.section ?? 'A');
    _instEmailCtrl = TextEditingController(text: u?.institutionalEmail ?? '');
    _phoneCtrl = TextEditingController(text: u?.phone ?? '');
    _bioCtrl = TextEditingController(text: u?.bio ?? '');
    _skillsCtrl = TextEditingController(text: (u?.skills ?? const []).join(', '));
    _githubCtrl = TextEditingController(text: u?.githubUrl ?? '');
    _linkedinCtrl = TextEditingController(text: u?.linkedinUrl ?? '');
    _semester = u?.semester ?? widget.service.selectedSemester;
    _branch = u?.branch ?? widget.service.selectedBranch;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rollCtrl.dispose();
    _cgpaCtrl.dispose();
    _sectionCtrl.dispose();
    _instEmailCtrl.dispose();
    _phoneCtrl.dispose();
    _bioCtrl.dispose();
    _skillsCtrl.dispose();
    _githubCtrl.dispose();
    _linkedinCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final skillsList = _skillsCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final parsedCgpa = double.tryParse(_cgpaCtrl.text.trim());
    final err = await ref.read(authControllerProvider.notifier).updateProfileFields({
      if (_nameCtrl.text.trim().isNotEmpty) 'fullName': _nameCtrl.text.trim(),
      'rollNumber': _rollCtrl.text.trim(),
      'cgpa': ?parsedCgpa,
      'branch': _branch,
      'semester': _semester,
      'section': _sectionCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'bio': _bioCtrl.text.trim(),
      'githubUrl': _githubCtrl.text.trim(),
      'linkedinUrl': _linkedinCtrl.text.trim(),
      'skills': skillsList,
    });
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (err == null) _editing = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Student Info Details saved to PostgreSQL database'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final isDark = AppColors.isDark(context);
    final isIndividual =
        user == null || user.accountType == 'INDIVIDUAL' || user.universityId == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: isDark
                        ? const Color(0xFF312E81)
                        : const Color(0xFFE0E7FF),
                    child: Text(
                      (user?.fullName.isNotEmpty == true ? user!.fullName[0] : 'A')
                          .toUpperCase(),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF4338CA),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.fullName ?? 'Student',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: textMain,
                          ),
                        ),
                        Text(
                          user?.email ?? 'Verified Account',
                          style: TextStyle(fontSize: 12, color: textMuted),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _InfoTag(
                              label: isIndividual
                                  ? 'Global User'
                                  : (user.universityName ?? 'Institutional'),
                              bg: AppColors.pastelPeriwinkle(context),
                              textMain: textMain,
                            ),
                            if ((user?.rollNumber ?? '').isNotEmpty)
                              _InfoTag(
                                label: user!.rollNumber!,
                                bg: AppColors.pastelMint(context),
                                textMain: textMain,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => setState(() => _editing = !_editing),
                    icon: Icon(_editing ? Icons.close_rounded : Icons.edit_outlined, size: 16),
                    label: Text(_editing ? 'Cancel' : 'Edit Info', style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              if (!_editing) ...[
                const SizedBox(height: 16),
                Divider(height: 1, color: border),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 20,
                  runSpacing: 12,
                  children: [
                    _DetailCell(
                      label: 'Roll Number',
                      value: (user?.rollNumber?.isNotEmpty == true)
                          ? user!.rollNumber!
                          : 'Not set',
                      textMain: textMain,
                      textMuted: textMuted,
                    ),
                    _DetailCell(
                      label: 'Current CGPA',
                      value: user?.cgpa != null
                          ? '${user!.cgpa!.toStringAsFixed(1)} / 10.0'
                          : 'Not set',
                      textMain: textMain,
                      textMuted: textMuted,
                    ),
                    _DetailCell(
                      label: 'Branch & Sem',
                      value: '${user?.branch ?? widget.service.selectedBranch} · Sem ${user?.semester ?? widget.service.selectedSemester}',
                      textMain: textMain,
                      textMuted: textMuted,
                    ),
                    _DetailCell(
                      label: 'Section & Role',
                      value: 'Sec ${user?.section ?? 'A'} · ${user?.role ?? 'STUDENT'}',
                      textMain: textMain,
                      textMuted: textMuted,
                    ),
                    _DetailCell(
                      label: 'Campus Email',
                      value: (user?.institutionalEmail?.isNotEmpty == true)
                          ? user!.institutionalEmail!
                          : (user?.email ?? 'Not linked'),
                      textMain: textMain,
                      textMuted: textMuted,
                    ),
                    _DetailCell(
                      label: 'Phone',
                      value: (user?.phone?.isNotEmpty == true) ? user!.phone! : 'Not set',
                      textMain: textMain,
                      textMuted: textMuted,
                    ),
                  ],
                ),
                if ((user?.bio ?? '').isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('BIO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: textMuted)),
                  const SizedBox(height: 4),
                  Text(user!.bio!, style: TextStyle(fontSize: 12.5, color: textMain)),
                ],
                if (user?.skills.isNotEmpty == true) ...[
                  const SizedBox(height: 14),
                  Text('SKILLS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: textMuted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: user!.skills
                        .map((s) => Chip(
                              label: Text(s, style: const TextStyle(fontSize: 11)),
                              visualDensity: VisualDensity.compact,
                            ))
                        .toList(),
                  ),
                ],
              ] else ...[
                const SizedBox(height: 16),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: _rollCtrl, decoration: const InputDecoration(labelText: 'Roll Number'))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _cgpaCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'CGPA (e.g. 9.1)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: ['CSE', 'ECE', 'DSAI', 'MECH'].contains(_branch) ? _branch : 'CSE',
                        decoration: const InputDecoration(labelText: 'Branch'),
                        items: ['CSE', 'ECE', 'DSAI', 'MECH']
                            .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _branch = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _semester.clamp(1, 8),
                        decoration: const InputDecoration(labelText: 'Semester'),
                        items: [1, 2, 3, 4, 5, 6, 7, 8]
                            .map((s) => DropdownMenuItem(value: s, child: Text('Sem $s')))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _semester = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: _sectionCtrl, decoration: const InputDecoration(labelText: 'Section'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Phone'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: _bioCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Bio / Headline')),
                const SizedBox(height: 10),
                TextField(controller: _skillsCtrl, decoration: const InputDecoration(labelText: 'Skills (comma separated)')),
                const SizedBox(height: 10),
                TextField(controller: _githubCtrl, decoration: const InputDecoration(labelText: 'GitHub URL')),
                const SizedBox(height: 10),
                TextField(controller: _linkedinCtrl, decoration: const InputDecoration(labelText: 'LinkedIn URL')),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: Text(_saving ? 'Saving...' : 'Save Info Details'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoTag extends StatelessWidget {
  const _InfoTag({required this.label, required this.bg, required this.textMain});
  final String label;
  final Color bg;
  final Color textMain;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: textMain)),
    );
  }
}

class _DetailCell extends StatelessWidget {
  const _DetailCell({
    required this.label,
    required this.value,
    required this.textMain,
    required this.textMuted,
  });
  final String label;
  final String value;
  final Color textMain;
  final Color textMuted;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10.5, color: textMuted)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: textMain)),
        ],
      ),
    );
  }
}

/// Subjects Catalog extracted dynamically from synced timetable & attendance
class AcademicSubjectsView extends StatelessWidget {
  const AcademicSubjectsView({super.key, required this.service});
  final AcademicsService service;

  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final subjectMap = <String, ({String name, int slotsPerWeek, String faculty, int? att})>{};
    for (final day in service.timetable) {
      for (final slot in day.slots) {
        final cur = subjectMap[slot.subjectName];
        subjectMap[slot.subjectName] = (
          name: slot.subjectName,
          slotsPerWeek: (cur?.slotsPerWeek ?? 0) + 1,
          faculty: slot.faculty,
          att: cur?.att,
        );
      }
    }
    for (final a in service.attendance) {
      final cur = subjectMap[a.subject];
      subjectMap[a.subject] = (
        name: a.subject,
        slotsPerWeek: cur?.slotsPerWeek ?? 0,
        faculty: cur?.faculty ?? 'Course Faculty',
        att: a.attendancePct,
      );
    }
    final subjects = subjectMap.values.toList();

    if (subjects.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border),
        ),
        child: Text(
          'Subjects appear automatically once timetable or attendance records sync.',
          style: TextStyle(color: textMuted),
        ),
      );
    }

    return Column(
      children: subjects.map((s) {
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.pastelPeriwinkle(context),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  s.name.isNotEmpty ? s.name[0].toUpperCase() : 'S',
                  style: TextStyle(fontWeight: FontWeight.w800, color: textMain),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: textMain)),
                    Text('${s.faculty} • ${s.slotsPerWeek} classes/wk',
                        style: TextStyle(fontSize: 11.5, color: textMuted)),
                  ],
                ),
              ),
              if (s.att != null)
                Chip(
                  label: Text('${s.att}%', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

/// Academic Calendar Agenda combining Timetable + Assignments + Exams + Events
class AcademicCalendarView extends StatelessWidget {
  const AcademicCalendarView({super.key, required this.service});
  final AcademicsService service;

  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Academic Calendar & Deadlines',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: textMain)),
        const SizedBox(height: 10),
        if (service.exams.isEmpty && service.assignments.isEmpty && service.events.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border),
            ),
            child: Text('No upcoming exams, deadlines, or events found.', style: TextStyle(color: textMuted)),
          ),
        ...service.exams.map((e) => _CalendarRow(
              badge: 'EXAM',
              title: e.title,
              meta: '${e.subject} • ${e.dateStr} · ${e.room}',
              bg: AppColors.pastelBlush(context),
              textMain: textMain,
              textMuted: textMuted,
            )),
        ...service.assignments.map((a) => _CalendarRow(
              badge: 'DUE',
              title: a.title,
              meta: '${a.subject} • ${a.dueDate}',
              bg: AppColors.pastelApricot(context),
              textMain: textMain,
              textMuted: textMuted,
            )),
        ...service.events.map((ev) => _CalendarRow(
              badge: 'EVENT',
              title: ev.title,
              meta: '${ev.dateTimeStr} · ${ev.venue}',
              bg: AppColors.pastelMint(context),
              textMain: textMain,
              textMuted: textMuted,
            )),
      ],
    );
  }
}

class _CalendarRow extends StatelessWidget {
  const _CalendarRow({
    required this.badge,
    required this.title,
    required this.meta,
    required this.bg,
    required this.textMain,
    required this.textMuted,
  });

  final String badge;
  final String title;
  final String meta;
  final Color bg;
  final Color textMain;
  final Color textMuted;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(badge,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: textMain)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: textMain)),
                Text(meta, style: TextStyle(fontSize: 11.5, color: textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// MCP Connectors & Campus Gmail Inbox Sync Center
class AcademicMcpSyncView extends StatelessWidget {
  const AcademicMcpSyncView({super.key, required this.service});
  final AcademicsService service;

  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.pastelSky(context),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Icon(Icons.hub_outlined, color: textMain),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.gmailConnected
                          ? 'Gmail MCP Synced (${service.gmailEmail ?? 'Connected'})'
                          : 'Gmail & Calendar MCP Connector',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: textMain),
                    ),
                    Text(
                      service.lastSyncStatus ?? 'Pull official college emails & circular deadlines automatically.',
                      style: TextStyle(fontSize: 11.5, color: textMuted),
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: () async {
                  final msg = await service.runGmailInboxSync();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                },
                child: const Text('Sync Now'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Icon(Icons.cloud_sync_outlined, color: textMain),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PostgreSQL Cloud Sync', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: textMain)),
                    Text('Timetable, attendance, notes, tasks, exams, and profile synced live.',
                        style: TextStyle(fontSize: 11.5, color: textMuted)),
                  ],
                ),
              ),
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
