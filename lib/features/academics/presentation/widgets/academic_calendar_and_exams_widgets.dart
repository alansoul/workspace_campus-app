// ============================================================================
// academic_calendar_and_exams_widgets.dart
// Purpose: Monthly unified academic calendar (`AcademicCalendarBoard`) and
//   examinations / lab practicals hub (`RichExamsBoard`), including loose date
//   parsing, category color badges, countdown cards, and PDF attachment actions.
// Role in app: Rendered inside the Academics hub tabs (`Calendar`, `Exams`,
//   and `Practicals`). Consumes data and file URLs from `AcademicsService` and
//   launches creation modals from `academics_dialogs.dart`.
// ============================================================================

import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/external_url_helper.dart';
import '../../data/models/academics_models.dart';
import '../../data/services/academics_service.dart';
import 'academics_dialogs.dart';

/// Normalized calendar item aggregating exams, deadlines, practicals, events, and classes.
class _AgendaEntry {
  /// Unique entry identifier prefixed by category (e.g., `ex-...`, `asg-...`).
  final String id;

  /// Primary display title shown in the day agenda card.
  final String title;

  /// Entry category used for filtering and color-coding.
  final String category; // Exam | Assignment | Practical | Event | Class

  /// Optional formatted time or deadline label shown on the agenda card.
  final String? timeStr;

  /// Optional secondary line (such as subject, priority, or organizer).
  final String? subtitle;

  /// Optional room, lab, or campus venue string.
  final String? venue;

  /// Optional longer syllabus or description text.
  final String? details;

  /// Optional attachment URL for a datesheet, circular, or lab manual.
  final String? attachmentUrl;

  /// Optional human-readable file name for the attachment button.
  final String? attachmentName;

  /// Creates an `_AgendaEntry` for display in `AcademicCalendarBoard`.
  const _AgendaEntry({
    required this.id,
    required this.title,
    required this.category,
    this.timeStr,
    this.subtitle,
    this.venue,
    this.details,
    this.attachmentUrl,
    this.attachmentName,
  });
}

/// Parses varied date strings into a date-only `DateTime`, using `fallbackYear`
/// when the input omits a year, or returns `null` if no format matches.
DateTime? _parseLooseDate(String? raw, int fallbackYear) {
  final s = (raw ?? '').trim();
  if (s.isEmpty) return null;

  // 1. Try ISO-style YYYY-MM-DD anywhere inside the string.
  final iso = RegExp(r'\b(20\d{2})-(\d{1,2})-(\d{1,2})\b').firstMatch(s);
  if (iso != null) {
    return DateTime(
      int.parse(iso.group(1)!),
      int.parse(iso.group(2)!),
      int.parse(iso.group(3)!),
    );
  }

  // 2. Try DD/MM/YYYY or DD-MM-YYYY with basic month/day range validation.
  final dmy = RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](20\d{2})\b').firstMatch(s);
  if (dmy != null) {
    final d = int.parse(dmy.group(1)!);
    final m = int.parse(dmy.group(2)!);
    final y = int.parse(dmy.group(3)!);
    if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
      return DateTime(y, m, d);
    }
  }

  // Lookup table for abbreviated English month names used in step 3.
  const monMap = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'sept': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  // 3. Try named-month dates such as "14 Oct" or "14 October 2026".
  final named = RegExp(
    r'\b(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Sept|Oct|Nov|Dec)[a-z]*[\s,]*(20\d{2})?\b',
    caseSensitive: false,
  ).firstMatch(s);
  if (named != null) {
    final key = named.group(2)!.toLowerCase();
    // Preserve 'sept' (4 chars) while normalizing all other months to 3 chars.
    final mIdx = monMap[key.substring(0, key.length >= 4 && key.startsWith('sept') ? 4 : 3)];
    if (mIdx != null) {
      return DateTime(
        named.group(3) != null ? int.parse(named.group(3)!) : fallbackYear,
        mIdx,
        int.parse(named.group(1)!),
      );
    }
  }

  // 4. Final fallback to Dart's built-in ISO/timestamp parser, normalized to midnight.
  final parsed = DateTime.tryParse(s);
  if (parsed != null) return DateTime(parsed.year, parsed.month, parsed.day);
  return null;
}

/// Maps an agenda `category` string to its badge and calendar-dot accent color.
Color _categoryColor(String category) {
  switch (category) {
    case 'Exam':
      return const Color(0xFFE11D48);
    case 'Assignment':
      return const Color(0xFF4F46E5);
    case 'Practical':
      return const Color(0xFF059669);
    case 'Event':
      return const Color(0xFFD97706);
    case 'Class':
      return const Color(0xFF0284C7);
    default:
      return const Color(0xFF0D9488);
  }
}

/// Resolves an authenticated file URL via `service` and opens the attachment externally.
Future<void> _openAcademicAttachment(
  BuildContext context,
  AcademicsService service,
  String url,
  String? label,
) async {
  final authorized = await service.buildAuthorizedFileUrl(url);
  // Guard against widget disposal while waiting for the auth token/URL helper.
  if (!context.mounted) return;
  await openExternalUrlSafely(context, authorized, label: label);
}

/// Rich Monthly Academic Calendar initialized to current month, with category filters & Day Agenda
class AcademicCalendarBoard extends StatefulWidget {
  /// Creates an `AcademicCalendarBoard` backed by `service`.
  const AcademicCalendarBoard({super.key, required this.service});

  /// Academics service providing exams, assignments, practicals, events, and timetable data.
  final AcademicsService service;

  /// Creates the mutable calendar state initialized to today's month and day.
  @override
  State<AcademicCalendarBoard> createState() => _AcademicCalendarBoardState();
}

/// State for `AcademicCalendarBoard`, managing the visible month, selected day, and category filters.
class _AcademicCalendarBoardState extends State<AcademicCalendarBoard> {
  /// Currently displayed calendar year.
  late int _year;

  /// Currently displayed 1-based calendar month (`1`..`12`).
  late int _month;

  /// Currently selected 1-based day of `_month` shown in the agenda panel.
  late int _selectedDay;

  /// Active category chip filter (`'All'` or a single category name).
  String _categoryFilter = 'All';

  /// Whether recurring weekly timetable classes should appear on the monthly grid.
  bool _includeClasses = true;

  /// Initializes the calendar selection to today's date.
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    _selectedDay = now.day;
  }

  /// Collects all matching agenda items for `_year` and `_month`, keyed by day-of-month (`1..daysInMonth`).
  Map<int, List<_AgendaEntry>> _buildMonthEntries() {
    final daysInMonth = DateTime(_year, _month + 1, 0).day;
    final map = <int, List<_AgendaEntry>>{};
    // Helper that validates month bounds and applies the active category filter before inserting.
    void add(int day, _AgendaEntry entry) {
      if (day < 1 || day > daysInMonth) return;
      if (_categoryFilter != 'All' && entry.category != _categoryFilter) return;
      map.putIfAbsent(day, () => <_AgendaEntry>[]).add(entry);
    }

    // Add exams occurring in the displayed month/year.
    for (final ex in widget.service.exams) {
      final dt = _parseLooseDate(ex.dateStr, _year);
      if (dt != null && dt.year == _year && dt.month == _month) {
        add(
          dt.day,
          _AgendaEntry(
            id: 'ex-${ex.id}',
            title: ex.title,
            category: 'Exam',
            timeStr: ex.timeStr.isNotEmpty ? ex.timeStr : '09:30 AM',
            subtitle: '${ex.subject} · ${ex.type}',
            venue: ex.room,
            details: ex.syllabus,
            attachmentUrl: ex.attachmentUrl,
            attachmentName: ex.attachmentName,
          ),
        );
      }
    }

    // Add assignment due dates occurring in the displayed month/year.
    for (final a in widget.service.assignments) {
      final dt = _parseLooseDate(a.dueDate, _year);
      if (dt != null && dt.year == _year && dt.month == _month) {
        add(
          dt.day,
          _AgendaEntry(
            id: 'asg-${a.id}',
            title: a.title,
            category: 'Assignment',
            timeStr: 'Due Date',
            subtitle: '${a.subject} · ${a.priority}',
            details: a.description,
            attachmentUrl: a.attachmentUrl,
            attachmentName: a.attachments.isNotEmpty ? a.attachments.first : null,
          ),
        );
      }
    }

    // Add practical deadlines occurring in the displayed month/year.
    for (final p in widget.service.practicals) {
      final dt = _parseLooseDate(p.dueDateStr ?? p.dueInDaysText, _year);
      if (dt != null && dt.year == _year && dt.month == _month) {
        add(
          dt.day,
          _AgendaEntry(
            id: 'pr-${p.id}',
            title: p.title,
            category: 'Practical',
            timeStr: p.dueInDaysText,
            subtitle: p.subject,
            venue: p.labName,
            attachmentUrl: p.attachmentUrl,
            attachmentName: p.attachmentName,
          ),
        );
      }
    }

    // Add campus events occurring in the displayed month/year.
    for (final ev in widget.service.events) {
      final dt = _parseLooseDate(ev.dateTimeStr, _year);
      if (dt != null && dt.year == _year && dt.month == _month) {
        add(
          dt.day,
          _AgendaEntry(
            id: 'ev-${ev.id}',
            title: ev.title,
            category: 'Event',
            timeStr: ev.dateTimeStr,
            subtitle: '${ev.category} · ${ev.organizer}',
            venue: ev.venue,
            details: ev.description,
            attachmentUrl: ev.attachmentUrl,
            attachmentName: ev.attachmentName,
          ),
        );
      }
    }

    // Expand weekly timetable classes onto matching weekdays, excluding lunch/break slots.
    if (_includeClasses || _categoryFilter == 'Class') {
      const wdNames = [
        '',
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];
      for (int d = 1; d <= daysInMonth; d++) {
        final wd = wdNames[DateTime(_year, _month, d).weekday];
        final dayObj = widget.service.timetable.where(
          (t) => t.day.toLowerCase() == wd.toLowerCase(),
        );
        for (final tt in dayObj) {
          for (final slot in tt.slots) {
            if (slot.subjectName.toLowerCase().contains('lunch') ||
                slot.subjectName.toLowerCase().contains('break')) {
              continue;
            }
            add(
              d,
              _AgendaEntry(
                id: 'cls-$d-${slot.id}',
                title: slot.subjectName,
                category: 'Class',
                timeStr: '${slot.startTime} - ${slot.endTime}',
                subtitle: '${slot.type} · ${slot.faculty}',
                venue: slot.room,
              ),
            );
          }
        }
      }
    }

    return map;
  }

  /// Builds the calendar header, filter chips, interactive month grid, and selected-day agenda panel.
  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    final now = DateTime.now();
    const monthNames = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    // Compute Sunday-first leading blank cells and fetch entries for the selected date.
    final firstDay = DateTime(_year, _month, 1);
    final firstOffset = firstDay.weekday % 7; // Sunday = 0
    final daysInMonth = DateTime(_year, _month + 1, 0).day;
    final entriesMap = _buildMonthEntries();
    final dayAgenda = entriesMap[_selectedDay] ?? const <_AgendaEntry>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Emerald-Teal Rich Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? const [Color(0xFF0D2322), Color(0xFF0F172A)]
                  : const [Color(0xFFECFDF5), Color(0xFFF0F9FF)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.calendar_month_rounded,
                      color: Color(0xFF0D9488), size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Unified Academic Calendar',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: textMain,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      final n = DateTime.now();
                      setState(() {
                        _year = n.year;
                        _month = n.month;
                        _selectedDay = n.day;
                      });
                    },
                    child: const Text('Today',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0D9488))),
                  ),
                ],
              ),
              Text(
                '${widget.service.exams.length} exams · ${widget.service.assignments.length} deadlines · ${widget.service.events.length} events',
                style: TextStyle(fontSize: 12, color: textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Category Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final cat in ['All', 'Exam', 'Assignment', 'Practical', 'Event', 'Class'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(cat == 'All' ? 'All Items' : '${cat}s',
                        style: const TextStyle(fontSize: 11.5)),
                    selected: _categoryFilter == cat,
                    onSelected: (_) => setState(() => _categoryFilter = cat),
                  ),
                ),
              FilterChip(
                label: const Text('Show Classes', style: TextStyle(fontSize: 11.5)),
                selected: _includeClasses,
                onSelected: (v) => setState(() => _includeClasses = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Interactive Month Grid Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () {
                      final prev = DateTime(_year, _month - 1, 1);
                      setState(() {
                        _year = prev.year;
                        _month = prev.month;
                        _selectedDay = 1;
                      });
                    },
                  ),
                  Text(
                    '${monthNames[_month]} $_year',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: textMain,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: () {
                      final next = DateTime(_year, _month + 1, 1);
                      setState(() {
                        _year = next.year;
                        _month = next.month;
                        _selectedDay = 1;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: const ['S', 'M', 'T', 'W', 'T', 'F', 'S']
                    .map((w) => Expanded(
                          child: Center(
                            child: Text(w,
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.grey)),
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 6),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: firstOffset + daysInMonth,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: 0.92,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                ),
                itemBuilder: (context, index) {
                  // Render empty spacer cells before day 1, then each day tile with up to 4 category dots.
                  if (index < firstOffset) return const SizedBox.shrink();
                  final day = index - firstOffset + 1;
                  final items = entriesMap[day] ?? const <_AgendaEntry>[];
                  final isSelected = _selectedDay == day;
                  final isToday =
                      now.year == _year && now.month == _month && now.day == day;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _selectedDay = day),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF0D9488).withValues(alpha: 0.16)
                            : isToday
                                ? const Color(0xFF0284C7).withValues(alpha: 0.1)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF0D9488)
                              : border.withValues(alpha: 0.5),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  isToday || isSelected ? FontWeight.w900 : FontWeight.w600,
                              color: isToday
                                  ? const Color(0xFF0284C7)
                                  : isSelected
                                      ? const Color(0xFF0D9488)
                                      : textMain,
                            ),
                          ),
                          if (items.isNotEmpty)
                            Wrap(
                              spacing: 2,
                              children: items
                                  .take(4)
                                  .map((e) => Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: _categoryColor(e.category),
                                          shape: BoxShape.circle,
                                        ),
                                      ))
                                  .toList(),
                            )
                          else
                            const SizedBox(height: 5),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Selected Day Agenda Panel
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Agenda · ${monthNames[_month]} $_selectedDay, $_year',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: textMain,
                    ),
                  ),
                  Chip(
                    label: Text('${dayAgenda.length}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Empty state when no items fall on `_selectedDay`, else render color-coded agenda cards.
              if (dayAgenda.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'No exams, deadlines, or events on this day.',
                      style: TextStyle(fontSize: 12.5, color: textMuted),
                    ),
                  ),
                )
              else
                ...dayAgenda.map((item) {
                  final color = _categoryColor(item.category);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: isDark ? 0.14 : 0.07),
                      borderRadius: BorderRadius.circular(16),
                      border: Border(left: BorderSide(color: color, width: 4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                item.category,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                            const Spacer(),
                            if (item.timeStr != null)
                              Text(item.timeStr!,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: textMuted)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(item.title,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: textMain)),
                        if (item.subtitle != null)
                          Text(item.subtitle!,
                              style: TextStyle(fontSize: 12, color: textMuted)),
                        if (item.venue != null && item.venue!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text('Venue: ${item.venue}',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: textMain)),
                          ),
                        if (item.attachmentUrl != null &&
                            item.attachmentUrl!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: OutlinedButton.icon(
                              onPressed: () => _openAcademicAttachment(
                                context,
                                widget.service,
                                item.attachmentUrl!,
                                item.attachmentName,
                              ),
                              icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
                              label: Text(item.attachmentName ?? 'Open Attached PDF',
                                  style: const TextStyle(fontSize: 11.5)),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}

/// Redesigned Exams & Practicals View with emerald-teal palette, countdown hero & PDF opens
class RichExamsBoard extends StatelessWidget {
  /// Creates a `RichExamsBoard` in either Exams (`0`) or Practicals (`1`) mode.
  const RichExamsBoard({
    super.key,
    required this.service,
    required this.initialMode,
  });

  /// Academics service providing exam/practical lists and file download helpers.
  final AcademicsService service;

  /// Display mode selector: `0` shows Examinations Hub; `1` shows Practicals & Lab Records.
  final int initialMode; // 0 = Exams, 1 = Practicals

  /// Formats a human-readable countdown relative to today, or returns `dateStr` if unparseable.
  String _countdownText(String dateStr) {
    final dt = _parseLooseDate(dateStr, DateTime.now().year);
    if (dt == null) return dateStr;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = dt.difference(today).inDays;
    if (diff < 0) return 'Completed';
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    return 'In $diff days';
  }

  /// Builds either the Practicals checklist view (`initialMode == 1`) or the Examinations Hub (`initialMode == 0`).
  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final card = AppColors.card(context);
    final border = AppColors.cardBorder(context);
    final textMain = AppColors.textMain(context);
    final textMuted = AppColors.textMuted(context);

    // Mode 1: Practicals & Lab Records checklist with manual open/download buttons.
    if (initialMode == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Practicals & Lab Records',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: textMain)),
                    Text('Lab experiments, manuals & submission deadlines',
                        style: TextStyle(fontSize: 12, color: textMuted)),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => showCreatePracticalDialog(context, service),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Practical'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (service.practicals.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: border),
              ),
              child: Center(
                child: Text('No lab practicals posted yet.',
                    style: TextStyle(color: textMuted)),
              ),
            )
          else
            ...service.practicals.map((p) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.completed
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
                          Checkbox(
                            value: p.completed,
                            shape: const CircleBorder(),
                            onChanged: (v) => service.togglePracticalComplete(
                                p.id, v ?? !p.completed),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.title,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: textMain,
                                      decoration: p.completed
                                          ? TextDecoration.lineThrough
                                          : null,
                                    )),
                                Text('${p.subject} · ${p.labName} · ${p.dueDateStr != null && p.dueDateStr!.isNotEmpty ? '${p.dueDateStr} · ' : ''}${p.dueInDaysText}',
                                    style:
                                        TextStyle(fontSize: 12, color: textMuted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (p.attachmentUrl != null && p.attachmentUrl!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 12, top: 4),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _openAcademicAttachment(
                                  context,
                                  service,
                                  p.attachmentUrl!,
                                  p.attachmentName,
                                ),
                                icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
                                label: Text(p.attachmentName ?? 'Open Lab Manual',
                                    style: const TextStyle(fontSize: 11.5)),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  final authorized = await service
                                      .buildAuthorizedFileUrl(p.attachmentUrl!);
                                  if (context.mounted) {
                                    await downloadCampusFileSafely(
                                      context,
                                      service.dio,
                                      authorized,
                                      fileName: p.attachmentName ?? '${p.title}.pdf',
                                    );
                                  }
                                },
                                icon: const Icon(Icons.download_rounded, size: 15),
                                label: const Text('Save', style: TextStyle(fontSize: 11.5)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                )),
        ],
      );
    }

    // Mode 0: Sort exams chronologically (pushing unparseable dates to the end) and pick the next upcoming exam.
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final sortedExams = [...service.exams]..sort((a, b) {
        final da = _parseLooseDate(a.dateStr, now.year);
        final db = _parseLooseDate(b.dateStr, now.year);
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
    // Prefer the first exam on or after today; fall back to the most recent past exam if all finished.
    final nextUp = sortedExams.firstWhere(
      (ex) {
        final dt = _parseLooseDate(ex.dateStr, now.year);
        return dt == null || !dt.isBefore(todayMidnight);
      },
      orElse: () => sortedExams.isNotEmpty
          ? sortedExams.last
          : const ExamModel(id: '', title: '', subject: '', dateStr: ''),
    );
    final effectiveNextUp = nextUp.id.isNotEmpty ? nextUp : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Examinations Hub',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: textMain)),
                  Text('Countdown, halls, syllabus & auto-fetched datesheet PDFs',
                      style: TextStyle(fontSize: 12, color: textMuted)),
                ],
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => showCreateExamDialog(context, service),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Exam'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Dark-emerald countdown hero card highlighting the next upcoming exam and its datesheet.
        if (effectiveNextUp != null) ...[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F172A), Color(0xFF134E4A), Color(0xFF065F46)],
              ),
              borderRadius: BorderRadius.circular(24),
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
                        color: const Color(0xFFFBBF24),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text('NEXT EXAM',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A))),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _countdownText(effectiveNextUp.dateStr),
                        style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(effectiveNextUp.title,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
                const SizedBox(height: 4),
                Text(
                  '${effectiveNextUp.subject} · ${effectiveNextUp.dateStr} · ${effectiveNextUp.timeStr} · ${effectiveNextUp.room}',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
                if (effectiveNextUp.syllabus.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('Syllabus: ${effectiveNextUp.syllabus}',
                      style: const TextStyle(fontSize: 11.5, color: Colors.white)),
                ],
                if (effectiveNextUp.attachmentUrl != null &&
                    effectiveNextUp.attachmentUrl!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFBBF24),
                          foregroundColor: const Color(0xFF0F172A),
                        ),
                        onPressed: () => _openAcademicAttachment(
                          context,
                          service,
                          effectiveNextUp.attachmentUrl!,
                          effectiveNextUp.attachmentName,
                        ),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                        label: Text(effectiveNextUp.attachmentName ?? 'Open Datesheet PDF'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          final authorized = await service
                              .buildAuthorizedFileUrl(effectiveNextUp.attachmentUrl!);
                          if (context.mounted) {
                            await downloadCampusFileSafely(
                              context,
                              service.dio,
                              authorized,
                              fileName: effectiveNextUp.attachmentName ??
                                  '${effectiveNextUp.title}.pdf',
                            );
                          }
                        },
                        icon: const Icon(Icons.download_rounded, size: 16),
                        label: const Text('Save PDF'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Empty fallback or full chronological list of exam cards.
        if (sortedExams.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border),
            ),
            child: Center(
              child: Text(
                'No upcoming exams. Connect your university Gmail in MCP & Plugins to auto-fetch exam PDFs.',
                textAlign: TextAlign.center,
                style: TextStyle(color: textMuted),
              ),
            ),
          )
        else
          ...sortedExams.map((ex) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                      color: const Color(0xFF0D9488).withValues(alpha: 0.32)),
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
                            color: isDark
                                ? const Color(0xFF134E4A)
                                : const Color(0xFFCCFBF1),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${ex.type} · ${_countdownText(ex.dateStr)}',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? const Color(0xFF99F6E4)
                                  : const Color(0xFF0F766E),
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(ex.subject,
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: textMuted)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(ex.title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: textMain)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF141B2D)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('Date: ${ex.dateStr}',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: textMain)),
                          ),
                          Expanded(
                            child: Text('Time: ${ex.timeStr.isNotEmpty ? ex.timeStr : 'TBA'}',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: textMain)),
                          ),
                          Expanded(
                            child: Text('Room: ${ex.room.isNotEmpty ? ex.room : 'TBA'}',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: textMain)),
                          ),
                        ],
                      ),
                    ),
                    if (ex.syllabus.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Syllabus: ${ex.syllabus}',
                          style: TextStyle(fontSize: 11.5, color: textMuted)),
                    ],
                    if (ex.attachmentUrl != null &&
                        ex.attachmentUrl!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _openAcademicAttachment(
                              context,
                              service,
                              ex.attachmentUrl!,
                              ex.attachmentName,
                            ),
                            icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                            label: Text(ex.attachmentName ?? 'Open Datesheet',
                                style: const TextStyle(fontSize: 12)),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              final authorized = await service
                                  .buildAuthorizedFileUrl(ex.attachmentUrl!);
                              if (context.mounted) {
                                await downloadCampusFileSafely(
                                  context,
                                  service.dio,
                                  authorized,
                                  fileName: ex.attachmentName ?? '${ex.title}.pdf',
                                );
                              }
                            },
                            icon: const Icon(Icons.download_rounded, size: 16),
                            label: const Text('Save PDF', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              )),
      ],
    );
  }
}
