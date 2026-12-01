import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/app_colors.dart';
import '../../data/services/academics_service.dart';
import 'academics_dialogs.dart';

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: AppColors.textMuted(context)),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted(context), fontSize: 13),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMain(context),
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted(context),
                ),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          FilledButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text(actionLabel!, style: const TextStyle(fontSize: 12)),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.pastelHighlightInk(context),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
      ],
    );
  }
}

class TasksSection extends StatelessWidget {
  const TasksSection({super.key, required this.service});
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
        _SectionHeader(
          title: 'Personal Student Planner',
          subtitle: 'Private tasks synced to PostgreSQL',
          actionLabel: 'Task',
          onAction: () => showCreateTaskDialog(context, service),
        ),
        const SizedBox(height: 12),
        if (service.tasks.isEmpty)
          _EmptyStateCard(
            icon: Icons.check_circle_outline_rounded,
            message: 'No pending student tasks yet.',
            actionLabel: 'Add First Task',
            onAction: () => showCreateTaskDialog(context, service),
          )
        else
          ...service.tasks.map((t) {
            final tint = t.priority == 'HIGH'
                ? AppColors.pastelBlush(context)
                : t.isCompleted
                    ? AppColors.pastelMint(context)
                    : card;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: t.isCompleted,
                    shape: const CircleBorder(),
                    onChanged: (v) => service.toggleTask(t.id, v ?? !t.isCompleted),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textMain,
                            decoration: t.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${t.category}${t.dueDate != null ? ' · ${t.dueDate}' : ''}',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded,
                        size: 18, color: textMuted),
                    onPressed: () => service.deleteTask(t.id),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class AssignmentsSection extends StatefulWidget {
  const AssignmentsSection({super.key, required this.service});
  final AcademicsService service;

  @override
  State<AssignmentsSection> createState() => _AssignmentsSectionState();
}

class _AssignmentsSectionState extends State<AssignmentsSection> {
  String _statusFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final filtered = widget.service.assignments
        .where((a) => _statusFilter == 'All' || a.status == _statusFilter)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Coursework & Assignments',
          subtitle: 'Track submissions across subjects',
          actionLabel: 'Assignment',
          onAction: () => showCreateAssignmentDialog(context, widget.service),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['All', 'Not Started', 'In Progress', 'Submitted']
                .map((s) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(s, style: const TextStyle(fontSize: 11.5)),
                        selected: _statusFilter == s,
                        onSelected: (_) => setState(() => _statusFilter = s),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _EmptyStateCard(
            icon: Icons.assignment_outlined,
            message: 'No coursework matching $_statusFilter.',
            actionLabel: 'Add Assignment',
            onAction: () => showCreateAssignmentDialog(context, widget.service),
          )
        else
          ...filtered.map((a) {
            final submitted = a.status == 'Submitted';
            final bg = submitted
                ? AppColors.pastelMint(context)
                : (a.priority == 'High'
                    ? AppColors.pastelApricot(context)
                    : card);
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: bg,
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
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          a.subject,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.inkNavy,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        a.dueDate,
                        style: TextStyle(fontSize: 11, color: textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    a.title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: textMain,
                    ),
                  ),
                  if (a.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      a.description,
                      style: TextStyle(fontSize: 12, color: textMuted),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: ['Not Started', 'In Progress', 'Submitted']
                        .map((st) => ChoiceChip(
                              label: Text(st, style: const TextStyle(fontSize: 11)),
                              selected: a.status == st,
                              onSelected: (_) =>
                                  widget.service.updateAssignmentStatus(a.id, st),
                            ))
                        .toList(),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class ExamsAndPracticalsSection extends StatefulWidget {
  const ExamsAndPracticalsSection({super.key, required this.service});
  final AcademicsService service;

  @override
  State<ExamsAndPracticalsSection> createState() =>
      _ExamsAndPracticalsSectionState();
}

class _ExamsAndPracticalsSectionState extends State<ExamsAndPracticalsSection> {
  int _subTab = 0; // 0: Exams, 1: Practicals

  @override
  Widget build(BuildContext context) {
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Exams & Lab Practicals',
          subtitle: 'Datasheet schedules & lab manuals',
          actionLabel: _subTab == 0 ? 'Exam' : 'Lab',
          onAction: () => _subTab == 0
              ? showCreateExamDialog(context, widget.service)
              : showCreatePracticalDialog(context, widget.service),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            ChoiceChip(
              label: Text('Exams (${widget.service.exams.length})'),
              selected: _subTab == 0,
              onSelected: (_) => setState(() => _subTab = 0),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('Practicals (${widget.service.practicals.length})'),
              selected: _subTab == 1,
              onSelected: (_) => setState(() => _subTab = 1),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_subTab == 0) ...[
          if (widget.service.exams.isEmpty)
            _EmptyStateCard(
              icon: Icons.event_note_rounded,
              message: 'No upcoming exams posted yet.',
              actionLabel: 'Schedule Exam',
              onAction: () => showCreateExamDialog(context, widget.service),
            )
          else
            ...widget.service.exams.map((ex) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.pastelApricot(context),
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
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              ex.type,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.inkNavy,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${ex.dateStr} ${ex.timeStr}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: textMain,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        ex.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textMain,
                        ),
                      ),
                      Text(
                        '${ex.subject}${ex.room.isNotEmpty ? ' · ${ex.room}' : ''}',
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                      if (ex.syllabus.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Syllabus: ${ex.syllabus}',
                          style: TextStyle(fontSize: 11.5, color: textMain),
                        ),
                      ],
                    ],
                  ),
                )),
        ] else ...[
          if (widget.service.practicals.isEmpty)
            _EmptyStateCard(
              icon: Icons.science_outlined,
              message: 'No practical experiments added yet.',
              actionLabel: 'Add Practical',
              onAction: () =>
                  showCreatePracticalDialog(context, widget.service),
            )
          else
            ...widget.service.practicals.map((p) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.completed
                        ? AppColors.pastelMint(context)
                        : AppColors.pastelPeriwinkle(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      Checkbox(
                        value: p.completed,
                        shape: const CircleBorder(),
                        onChanged: (v) => widget.service
                            .togglePracticalComplete(p.id, v ?? !p.completed),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: textMain,
                                decoration: p.completed
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            Text(
                              '${p.subject} · ${p.labName} · ${p.dueInDaysText}',
                              style:
                                  TextStyle(fontSize: 11.5, color: textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )),
        ],
      ],
    );
  }
}

class NotesAndForumSection extends StatefulWidget {
  const NotesAndForumSection({super.key, required this.service});
  final AcademicsService service;

  @override
  State<NotesAndForumSection> createState() => _NotesAndForumSectionState();
}

class _NotesAndForumSectionState extends State<NotesAndForumSection> {
  int _subTab = 0; // 0: Notes & PYQs, 1: Forum Q&A

  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Lecture Drive & Peer Q&A',
          subtitle: 'Shared notes, PYQs & course forum',
          actionLabel: _subTab == 0 ? 'Note' : 'Ask Q',
          onAction: () => _subTab == 0
              ? showCreateNoteDialog(context, widget.service)
              : showCreateQuestionDialog(context, widget.service),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            ChoiceChip(
              label: Text('Notes & PYQs (${widget.service.notes.length})'),
              selected: _subTab == 0,
              onSelected: (_) => setState(() => _subTab = 0),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('Q&A Forum (${widget.service.questions.length})'),
              selected: _subTab == 1,
              onSelected: (_) => setState(() => _subTab = 1),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_subTab == 0) ...[
          if (widget.service.notes.isEmpty)
            _EmptyStateCard(
              icon: Icons.folder_copy_outlined,
              message: 'No notes uploaded yet.',
              actionLabel: 'Share Note Link',
              onAction: () => showCreateNoteDialog(context, widget.service),
            )
          else
            ...widget.service.notes.map((n) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppColors.pastelSky(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              n.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${n.subject} · Sem ${n.semester} ${n.branch} · ${n.downloads} downloads',
                              style:
                                  TextStyle(fontSize: 11.5, color: textMuted),
                            ),
                            Text(
                              'By ${n.authorName}',
                              style:
                                  TextStyle(fontSize: 11, color: textMuted),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          await widget.service.recordNoteDownload(n.id);
                          final uri = Uri.tryParse(n.fileUrl);
                          if (uri != null && await canLaunchUrl(uri)) {
                            await launchUrl(uri,
                                mode: LaunchMode.externalApplication);
                          }
                        },
                        icon: const Icon(Icons.download_rounded, size: 16),
                        label: const Text('Open'),
                      ),
                    ],
                  ),
                )),
        ] else ...[
          if (widget.service.questions.isEmpty)
            _EmptyStateCard(
              icon: Icons.forum_outlined,
              message: 'No course doubts posted yet.',
              actionLabel: 'Ask Peers',
              onAction: () =>
                  showCreateQuestionDialog(context, widget.service),
            )
          else
            ...widget.service.questions.map((q) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(15),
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.pastelPeriwinkle(context),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              q.subject,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: textMain,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            q.authorName,
                            style: TextStyle(fontSize: 11, color: textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        q.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        q.description,
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                    ],
                  ),
                )),
        ],
      ],
    );
  }
}

class EventsSection extends StatelessWidget {
  const EventsSection({super.key, required this.service});
  final AcademicsService service;

  @override
  Widget build(BuildContext context) {
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Campus Events & Fests',
          subtitle: 'Live PostgreSQL RSVPs across clubs',
          actionLabel: 'Event',
          onAction: () => showCreateEventDialog(context, service),
        ),
        const SizedBox(height: 12),
        if (service.events.isEmpty)
          _EmptyStateCard(
            icon: Icons.celebration_outlined,
            message: 'No campus events scheduled yet.',
            actionLabel: 'Create Event',
            onAction: () => showCreateEventDialog(context, service),
          )
        else
          ...service.events.map((evt) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: evt.isInterested
                      ? AppColors.pastelMint(context)
                      : AppColors.pastelBlush(context),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            evt.category,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.inkNavy,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${evt.registeredCount} going',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: textMain,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      evt.title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${evt.dateTimeStr} · ${evt.venue}',
                      style: TextStyle(fontSize: 12, color: textMuted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      evt.description,
                      style: TextStyle(fontSize: 12, color: textMain),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: () => service.toggleEventRsvp(evt),
                        icon: Icon(
                          evt.isInterested
                              ? Icons.check_circle_rounded
                              : Icons.star_outline_rounded,
                          size: 16,
                        ),
                        label: Text(evt.isInterested ? 'Going (RSVP)' : 'RSVP Now'),
                        style: FilledButton.styleFrom(
                          backgroundColor: evt.isInterested
                              ? const Color(0xFF059669)
                              : AppColors.pastelHighlightInk(context),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )),
      ],
    );
  }
}

class CampusDeskSection extends StatefulWidget {
  const CampusDeskSection({super.key, required this.service});
  final AcademicsService service;

  @override
  State<CampusDeskSection> createState() => _CampusDeskSectionState();
}

class _CampusDeskSectionState extends State<CampusDeskSection> {
  int _subTab = 0; // 0: Faculty, 1: Lost & Found, 2: Complaints

  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(
          title: 'Campus Directory & Help Desk',
          subtitle: 'Faculty cabins, Lost & Found, Hostel/Mess tickets',
          actionLabel: _subTab == 0
              ? 'Faculty'
              : _subTab == 1
                  ? 'Item'
                  : 'Ticket',
          onAction: () => _subTab == 0
              ? showCreateFacultyDialog(context, widget.service)
              : _subTab == 1
                  ? showCreateLostFoundDialog(context, widget.service)
                  : showCreateComplaintDialog(context, widget.service),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: Text('Faculty (${widget.service.facultyList.length})'),
                selected: _subTab == 0,
                onSelected: (_) => setState(() => _subTab = 0),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('Lost & Found (${widget.service.lostItems.length})'),
                selected: _subTab == 1,
                onSelected: (_) => setState(() => _subTab = 1),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('Help Desk (${widget.service.complaints.length})'),
                selected: _subTab == 2,
                onSelected: (_) => setState(() => _subTab = 2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_subTab == 0) ...[
          if (widget.service.facultyList.isEmpty)
            _EmptyStateCard(
              icon: Icons.badge_outlined,
              message: 'No faculty contacts added yet.',
              actionLabel: 'Add Faculty',
              onAction: () => showCreateFacultyDialog(context, widget.service),
            )
          else
            ...widget.service.facultyList.map((f) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppColors.pastelPeriwinkle(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${f.department} · ${f.cabin}',
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                      Text(
                        'Hours: ${f.officeHours}${f.email.isNotEmpty ? ' · ${f.email}' : ''}',
                        style: TextStyle(fontSize: 11.5, color: textMain),
                      ),
                    ],
                  ),
                )),
        ] else if (_subTab == 1) ...[
          if (widget.service.lostItems.isEmpty)
            _EmptyStateCard(
              icon: Icons.find_in_page_outlined,
              message: 'No lost or found reports.',
              actionLabel: 'Report Item',
              onAction: () =>
                  showCreateLostFoundDialog(context, widget.service),
            )
          else
            ...widget.service.lostItems.map((item) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: item.status == 'Claimed'
                        ? AppColors.pastelMint(context)
                        : AppColors.pastelApricot(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: textMain,
                              ),
                            ),
                            Text(
                              '${item.status} · ${item.location} · ${item.reportedDate}',
                              style: TextStyle(fontSize: 12, color: textMuted),
                            ),
                          ],
                        ),
                      ),
                      if (item.status != 'Claimed')
                        FilledButton.tonal(
                          onPressed: () =>
                              widget.service.markLostFoundClaimed(item.id),
                          child: const Text('Claim'),
                        ),
                    ],
                  ),
                )),
        ] else ...[
          if (widget.service.complaints.isEmpty)
            _EmptyStateCard(
              icon: Icons.support_agent_rounded,
              message: 'No hostel, mess, or academic grievances submitted.',
              actionLabel: 'Raise Ticket',
              onAction: () =>
                  showCreateComplaintDialog(context, widget.service),
            )
          else
            ...widget.service.complaints.map((c) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: c.status == 'RESOLVED'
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
                          Chip(
                            label: Text(c.category,
                                style: const TextStyle(fontSize: 10.5)),
                            padding: EdgeInsets.zero,
                          ),
                          const Spacer(),
                          Text(
                            c.status,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: c.status == 'RESOLVED'
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        c.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        c.description,
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                    ],
                  ),
                )),
        ],
      ],
    );
  }
}
