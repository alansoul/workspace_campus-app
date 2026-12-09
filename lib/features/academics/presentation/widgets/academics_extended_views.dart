import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../data/services/academics_service.dart';
import 'academic_calendar_and_exams_widgets.dart';
import 'academic_whatsapp_and_lostfound_widgets.dart';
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
    final isDark = AppColors.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.cardBorder(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.03),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.pastelPeriwinkle(context),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              icon,
              size: 26,
              color: AppColors.pastelHighlightInk(context),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted(context),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(
                actionLabel!,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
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
    final isDark = AppColors.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.cardBorder(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppColors.textMain(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted(context),
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(
                actionLabel!,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.pastelHighlightInk(context),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentedPillBar extends StatelessWidget {
  const _SegmentedPillBar({
    required this.items,
    required this.selectedIdx,
    required this.onSelect,
  });

  final List<({int idx, String label, IconData icon})> items;
  final int selectedIdx;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final activeColor = AppColors.pastelHighlightInk(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF141B2D) : const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Row(
        children: items.map((item) {
          final selected = item.idx == selectedIdx;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelect(item.idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  color: selected ? activeColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.icon,
                      size: 15,
                      color: selected ? Colors.white : AppColors.textMuted(context),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : AppColors.textMain(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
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
                  if (a.attachmentUrl != null && a.attachmentUrl!.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final url = await widget.service
                                .buildAuthorizedFileUrl(a.attachmentUrl!);
                            if (context.mounted) {
                              await openExternalUrlSafely(context, url,
                                  label: a.title);
                            }
                          },
                          icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
                          label: Text(
                            a.attachments.isNotEmpty
                                ? a.attachments.first
                                : 'Open Attachment',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            final url = await widget.service
                                .buildAuthorizedFileUrl(a.attachmentUrl!);
                            if (context.mounted) {
                              await downloadCampusFileSafely(
                                context,
                                widget.service.dio,
                                url,
                                fileName: a.attachments.isNotEmpty
                                    ? a.attachments.first
                                    : '${a.title}.pdf',
                              );
                            }
                          },
                          icon: const Icon(Icons.download_rounded, size: 15),
                          label: const Text('Save', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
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
  const ExamsAndPracticalsSection({
    super.key,
    required this.service,
    this.initialSubTab = 0,
  });
  final AcademicsService service;
  final int initialSubTab;

  @override
  State<ExamsAndPracticalsSection> createState() =>
      _ExamsAndPracticalsSectionState();
}

class _ExamsAndPracticalsSectionState extends State<ExamsAndPracticalsSection> {
  late int _subTab;

  @override
  void initState() {
    super.initState();
    _subTab = widget.initialSubTab;
  }

  @override
  void didUpdateWidget(covariant ExamsAndPracticalsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSubTab != widget.initialSubTab) {
      _subTab = widget.initialSubTab;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        RichExamsBoard(service: widget.service, initialMode: _subTab),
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
  String _selectedCategory = 'All';
  String _searchQuery = '';

  static const _categories = <String>[
    'All',
    'Lectures',
    'Notes',
    'Assignments',
    'Practicals',
    'Question Papers',
  ];

  String _cleanText(String raw) {
    return raw
        .replaceAll(RegExp(r'&#(?:8199|65279|847|8203|8204|8205|160);?'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _fileTypeLabel(String title, String url) {
    final probe = '$title $url'.toLowerCase();
    if (probe.contains('.ppt')) return 'PPT';
    if (probe.contains('.doc') || probe.contains('.txt')) return 'DOC';
    if (RegExp(r'\.(png|jpg|jpeg|webp|gif)\b').hasMatch(probe)) return 'IMG';
    return 'PDF';
  }

  String _safeSaveFileName(String title, String url) {
    final cleaned = _cleanText(title).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final lower = '$title $url'.toLowerCase();
    for (final ext in ['.pdf', '.pptx', '.ppt', '.docx', '.doc', '.png', '.jpg', '.jpeg', '.txt']) {
      if (cleaned.toLowerCase().endsWith(ext)) return cleaned;
      if (lower.contains(ext)) return '$cleaned$ext';
    }
    return '$cleaned.pdf';
  }

  @override
  Widget build(BuildContext context) {
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);
    final qLower = _searchQuery.trim().toLowerCase();

    final filteredNotes = widget.service.notes.where((n) {
      final matchesCat = _selectedCategory == 'All' ||
          n.category.toLowerCase() == _selectedCategory.toLowerCase();
      final matchesQuery = qLower.isEmpty ||
          n.title.toLowerCase().contains(qLower) ||
          n.subject.toLowerCase().contains(qLower) ||
          n.authorName.toLowerCase().contains(qLower);
      return matchesCat && matchesQuery;
    }).toList();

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
        _SegmentedPillBar(
          selectedIdx: _subTab,
          onSelect: (idx) => setState(() => _subTab = idx),
          items: [
            (
              idx: 0,
              label: 'Notes & PYQs (${widget.service.notes.length})',
              icon: Icons.folder_copy_rounded,
            ),
            (
              idx: 1,
              label: 'Q&A Forum (${widget.service.questions.length})',
              icon: Icons.forum_rounded,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_subTab == 0) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _categories
                  .map(
                    (cat) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(cat, style: const TextStyle(fontSize: 11.5)),
                        selected: _selectedCategory == cat,
                        onSelected: (_) => setState(() => _selectedCategory = cat),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search lecture notes, subject, author...',
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: border),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (filteredNotes.isEmpty)
            _EmptyStateCard(
              icon: Icons.folder_copy_outlined,
              message: widget.service.notes.isEmpty
                  ? 'No notes uploaded yet.'
                  : 'No materials match this filter.',
              actionLabel: 'Share Note Link',
              onAction: () => showCreateNoteDialog(context, widget.service),
            )
          else
            ...filteredNotes.map((n) {
              final badge = _fileTypeLabel(n.title, n.fileUrl);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.pastelSky(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(
                              alpha: AppColors.isDark(context) ? 0.14 : 0.85,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            badge,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: textMain,
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _cleanText(n.title),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: textMain,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: AppColors.isDark(context)
                                            ? 0.14
                                            : 0.72,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _cleanText(n.subject),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: textMain,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'Sem ${n.semester} ${n.branch} · ${n.downloads} downloads',
                                    style: TextStyle(
                                        fontSize: 11.5, color: textMuted),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Shared by ${_cleanText(n.authorName)} · ${n.category}',
                                style:
                                    TextStyle(fontSize: 11, color: textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () async {
                              await widget.service.recordNoteDownload(n.id);
                              final authorized = await widget.service
                                  .buildAuthorizedFileUrl(n.fileUrl);
                              if (context.mounted) {
                                await openExternalUrlSafely(context, authorized,
                                    label: _cleanText(n.title));
                              }
                            },
                            icon: const Icon(Icons.open_in_new_rounded, size: 15),
                            label: const Text('Open',
                                style: TextStyle(fontSize: 12)),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await widget.service.recordNoteDownload(n.id);
                              final authorized = await widget.service
                                  .buildAuthorizedFileUrl(n.fileUrl,
                                      forceDownload: true);
                              if (context.mounted) {
                                await downloadCampusFileSafely(
                                  context,
                                  widget.service.dio,
                                  authorized,
                                  fileName:
                                      _safeSaveFileName(n.title, n.fileUrl),
                                );
                              }
                            },
                            icon: const Icon(Icons.download_rounded, size: 15),
                            label: const Text('Save',
                                style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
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
          subtitle: 'Synced from Gmail, WhatsApp Groups & Campus RSVPs',
          actionLabel: 'Event',
          onAction: () => showCreateEventDialog(context, service),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => showWhatsAppGroupImportDialog(context, service),
            icon: const Icon(Icons.forum_outlined, size: 16),
            label: const Text('Import from WhatsApp Group Chats',
                style: TextStyle(fontSize: 12)),
          ),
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
                            color: AppColors.isDark(context)
                                ? Colors.white.withValues(alpha: 0.14)
                                : Colors.white.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            evt.category,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.isDark(context)
                                  ? Colors.white
                                  : AppColors.inkNavy,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(
                              alpha: AppColors.isDark(context) ? 0.25 : 0.05,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${evt.registeredCount} going',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: textMain,
                            ),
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
        _SegmentedPillBar(
          selectedIdx: _subTab,
          onSelect: (idx) => setState(() => _subTab = idx),
          items: [
            (
              idx: 0,
              label: 'Faculty (${widget.service.facultyList.length})',
              icon: Icons.badge_rounded,
            ),
            (
              idx: 1,
              label: 'Lost & Found (${widget.service.lostItems.length})',
              icon: Icons.find_in_page_rounded,
            ),
            (
              idx: 2,
              label: 'Help Desk (${widget.service.complaints.length})',
              icon: Icons.support_agent_rounded,
            ),
          ],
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
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: AppColors.isDark(context) ? 0.14 : 0.78,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          f.name.isNotEmpty ? f.name[0].toUpperCase() : 'F',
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
                            Text(
                              f.name,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: textMain,
                              ),
                            ),
                            const SizedBox(height: 2),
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
                      ),
                    ],
                  ),
                )),
        ] else if (_subTab == 1) ...[
          EnhancedLostFoundBoard(
            service: widget.service,
            defaultReporterName: 'Campus Student',
          ),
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
