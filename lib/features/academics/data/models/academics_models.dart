// ============================================================================
// academics_models.dart
// Purpose: Data models, JSON parsers, text cleaners, and credit/attendance
//          helpers for the Academics workspace.
// Role in app: Used by `AcademicsService` and Academics UI views across mobile
//              and desktop to decode backend API payloads consistently.
// ============================================================================

// Shared institutional HTML entity cleaner & IIIT credit rules across Mobile & Desktop
/// Lookup table mapping common HTML named entities to readable Unicode text.
const Map<String, String> _kHtmlNamedEntities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
  'ensp': ' ',
  'emsp': ' ',
  'thinsp': ' ',
  'ndash': '–',
  'mdash': '—',
  'lsquo': '‘',
  'rsquo': '’',
  'ldquo': '“',
  'rdquo': '”',
  'bull': '•',
  'hellip': '...',
  'rupee': '₹',
};

/// Cleans raw academic notice, email, or syllabus text by decoding HTML
/// entities, stripping markup tags and invisible characters, and normalizing
/// line breaks and whitespace.
String cleanAcademicMessageText(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  var text = raw;

  // Run two passes so double-encoded HTML entities (e.g. `&amp;nbsp;`) decode cleanly.
  for (var pass = 0; pass < 2; pass++) {
    final prev = text;
    // Decode decimal numeric entities (e.g. `&#160;`) and collapse zero-width spaces.
    text = text.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '');
      if (code == null || code <= 0 || code > 0x10ffff) return ' ';
      if (code == 160 ||
          (code >= 8192 && code <= 8207) ||
          code == 847 ||
          code == 65279 ||
          code == 173) {
        return ' ';
      }
      return String.fromCharCode(code);
    // Decode hexadecimal entities (e.g. `&#x00A0;`).
    }).replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '', radix: 16);
      if (code == null || code <= 0 || code > 0x10ffff) return ' ';
      if (code == 0xa0 ||
          (code >= 0x2000 && code <= 0x200f) ||
          code == 0x034f ||
          code == 0xfeff) {
        return ' ';
      }
      return String.fromCharCode(code);
    // Decode named HTML entities using `_kHtmlNamedEntities`.
    }).replaceAllMapped(RegExp(r'&([a-zA-Z]+);'), (m) {
      final name = (m.group(1) ?? '').toLowerCase();
      return _kHtmlNamedEntities[name] ?? m.group(0)!;
    });
    if (text == prev) break;
  }

  // Convert `<br>` and block-closing tags into newlines, strip remaining tags
  // and invisible formatting codepoints, and trim email quote `>` prefixes.
  return text
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</(p|div|li|tr|h[1-6])>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(
        RegExp(
          r'[\u034F\u061C\u115F\u1160\u17B4\u17B5\u180E\u2000-\u200F\u202A-\u202F\u205F-\u206F\u2800\u3164\uFEFF]',
        ),
        ' ',
      )
      .replaceAll(RegExp(r'\r\n?'), '\n')
      .split('\n')
      .map((l) => l.replaceFirst(RegExp(r'^>+\s?'), '').replaceAll(RegExp(r'[ \t]{2,}'), ' ').trim())
      .join('\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Estimates IIIT course credits (`0` to `4`) from `subjectName` and `code`,
/// falling back to `weeklyHours` when no curriculum pattern matches.
int computeIiitSubjectCredits(
  String subjectName, {
  String code = '',
  int weeklyHours = 4,
}) {
  final n = '$subjectName $code'.toLowerCase();
  // 0-credit non-graded/co-curricular activities and audit courses.
  if (RegExp(r'\b(music|yoga|sports|nss|ncc|audit|club|co-?curricular)\b|\b(ms101|yg101|cl101|cl102)\b',
          caseSensitive: false)
      .hasMatch(n)) {
    return 0;
  }
  // 1-credit seminar, ethics, environmental, and entrepreneurship courses.
  if (RegExp(r'\b(entrepreneurship|seminar|colloquium|ethics|environmental|en101|hs102)\b',
          caseSensitive: false)
      .hasMatch(n)) {
    return 1;
  }
  // 2-credit workshops, IoT, international languages, and communication skills.
  if (RegExp(
          r'\b(workshop|internet of things|iot|international language|ilc|communication skill|cs102|cs103|it101|it102|il101|hs101)\b',
          caseSensitive: false)
      .hasMatch(n)) {
    return 2;
  }
  // 3-credit electronics, management, and economics courses.
  if (RegExp(r'\b(digital electronics|verilog|de101|ec101|management|economics)\b',
          caseSensitive: false)
      .hasMatch(n)) {
    return 3;
  }
  // 4-credit core mathematics, computer science, data science, and AI courses.
  if (RegExp(
          r'\b(linear algebra|calcul[au]s|programming with c|data structure|operating system|dbms|database|algorithm|computer network|discrete|probability|ma101|ma102|cs101|cs2\d\d|ds\d\d\d|ai\d\d\d)\b',
          caseSensitive: false)
      .hasMatch(n)) {
    return 4;
  }
  // Fallback: map weekly contact hours into the 1-4 credit range.
  if (weeklyHours <= 1) return 1;
  if (weeklyHours == 2) return 2;
  if (weeklyHours == 3) return 3;
  return 4;
}

/// Returns `true` if `dayName` matches today's local weekday name.
bool _matchesCurrentWeekday(String dayName) {
  const weekdays = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];
  // `DateTime.weekday` is 1-based (1 = Monday .. 7 = Sunday).
  final nowIdx = DateTime.now().weekday - 1;
  if (nowIdx < 0 || nowIdx >= weekdays.length) return false;
  return dayName.trim().toLowerCase() == weekdays[nowIdx];
}

/// Represents a single class, lab, or tutorial period in a day's timetable.
class TimetableSlotModel {
  final String id;
  final String subjectName;
  final String code;
  final String type;
  final String startTime;
  final String endTime;
  final String room;
  final String faculty;

  /// Creates an immutable timetable slot entry.
  const TimetableSlotModel({
    required this.id,
    required this.subjectName,
    this.code = '',
    this.type = 'Theory',
    required this.startTime,
    required this.endTime,
    this.room = 'Room 138',
    this.faculty = 'Faculty',
  });

  /// Parses a timetable slot from JSON, generating a fallback `id` if omitted.
  factory TimetableSlotModel.fromJson(Map<String, dynamic> json) {
    return TimetableSlotModel(
      id: (json['id'] as String?) ??
          '${json['subjectName'] ?? 'slot'}-${json['startTime'] ?? ''}',
      subjectName: (json['subjectName'] as String?) ??
          (json['subject'] as String?) ??
          'Course Session',
      code: (json['code'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'Theory',
      startTime: (json['startTime'] as String?) ?? '09:00',
      endTime: (json['endTime'] as String?) ?? '10:00',
      room: (json['room'] as String?) ?? 'Lecture Hall',
      faculty: (json['faculty'] as String?) ?? 'Instructor',
    );
  }
}

/// Represents one weekday's ordered list of timetable slots.
class TimetableDayModel {
  final String day;
  final String dateStr;
  final bool isToday;
  final List<TimetableSlotModel> slots;

  /// Creates an immutable day schedule model.
  const TimetableDayModel({
    required this.day,
    this.dateStr = '',
    this.isToday = false,
    this.slots = const [],
  });

  /// Parses a weekday schedule from JSON, filtering out non-teaching breaks,
  /// deduplicating overlapping slots, sorting chronologically, and marking today.
  factory TimetableDayModel.fromJson(Map<String, dynamic> json) {
    final rawSlots = json['slots'];
    final seen = <String>{};
    final filtered = rawSlots is List
        ? rawSlots
            .whereType<Map<String, dynamic>>()
            .map(TimetableSlotModel.fromJson)
            .where((s) {
              // Exclude non-academic break periods (lunch, recess, tea break).
              if (RegExp(r'\b(lunch|recess|tea break|break)\b', caseSensitive: false)
                  .hasMatch(s.subjectName)) {
                return false;
              }
              // Deduplicate slots that share the same start time and subject name.
              final key =
                  '${s.startTime.trim().toLowerCase()}::${s.subjectName.trim().toLowerCase()}';
              if (seen.contains(key)) return false;
              seen.add(key);
              return true;
            })
            .toList()
        : <TimetableSlotModel>[];
    // Sort chronologically and cap to 8 periods per day for clean rendering.
    filtered.sort((a, b) => a.startTime.compareTo(b.startTime));
    final cappedSlots = filtered.take(8).toList(growable: false);
    final dayLabel = (json['day'] as String?) ?? 'Day';
    return TimetableDayModel(
      day: dayLabel,
      dateStr: (json['dateStr'] as String?) ?? '',
      isToday: _matchesCurrentWeekday(dayLabel),
      slots: cappedSlots,
    );
  }
}

/// Tracks attendance counts and statutory 75% threshold status for one subject.
class AttendanceSubjectModel {
  final String subject;
  final int attended;
  final int totalClasses;
  final int attendancePct;
  final String statusText;

  /// Creates an attendance record for a single subject.
  const AttendanceSubjectModel({
    required this.subject,
    required this.attended,
    required this.totalClasses,
    required this.attendancePct,
    this.statusText = '',
  });

  /// Whether attendance is strictly below the 75% statutory minimum.
  bool get isBelowStatutory75 => attendancePct < 75;

  /// Number of consecutive attended classes needed to reach >= 75%.
  int get classesNeededFor75 {
    if (!isBelowStatutory75 || totalClasses <= 0) return 0;
    // Solving `(attended + x) / (totalClasses + x) >= 3/4` yields `x >= 3*total - 4*attended`.
    final raw = (3 * totalClasses - 4 * attended);
    return raw <= 0 ? 0 : raw;
  }

  /// Returns a copy of this attendance record with updated counters.
  AttendanceSubjectModel copyWith({
    int? attended,
    int? totalClasses,
    int? attendancePct,
    String? statusText,
  }) {
    return AttendanceSubjectModel(
      subject: subject,
      attended: attended ?? this.attended,
      totalClasses: totalClasses ?? this.totalClasses,
      attendancePct: attendancePct ?? this.attendancePct,
      statusText: statusText ?? this.statusText,
    );
  }

  /// Parses a subject attendance entry from JSON, computing a fallback percentage
  /// when `attendancePct` is omitted (defaulting to 100% if no classes held).
  factory AttendanceSubjectModel.fromJson(Map<String, dynamic> json) {
    final attended = (json['attended'] as num?)?.toInt() ?? 0;
    final total = (json['totalClasses'] as num?)?.toInt() ??
        (json['total'] as num?)?.toInt() ??
        0;
    final computedPct =
        total > 0 ? ((attended / total) * 100).round() : 100;
    return AttendanceSubjectModel(
      subject: (json['subject'] as String?) ??
          (json['subjectName'] as String?) ??
          'Subject',
      attended: attended,
      totalClasses: total,
      attendancePct: (json['attendancePct'] as num?)?.toInt() ?? computedPct,
      statusText: (json['statusText'] as String?) ?? '',
    );
  }
}

/// Represents a downloadable file attachment on a campus notice or circular.
class NoticeAttachmentModel {
  final String name;
  final String url;
  final String? mimeType;

  /// Creates an attachment descriptor.
  const NoticeAttachmentModel({
    required this.name,
    required this.url,
    this.mimeType,
  });

  /// Parses an attachment descriptor from JSON.
  factory NoticeAttachmentModel.fromJson(Map<String, dynamic> json) =>
      NoticeAttachmentModel(
        name: (json['name'] as String?) ?? 'Document.pdf',
        url: (json['url'] as String?) ?? '',
        mimeType: json['mimeType'] as String?,
      );
}

/// Represents a campus announcement, bulletin, or synced institutional notice.
class CampusNoticeModel {
  final String id;
  final String title;
  final String category;
  final String summary;
  final bool isImportant;
  final String dateStr;
  final String? sender;
  final String? source;
  final String? attachmentName;
  final String? attachmentUrl;
  final List<NoticeAttachmentModel> attachmentsJson;

  /// Creates a campus notice model.
  const CampusNoticeModel({
    required this.id,
    required this.title,
    this.category = 'General',
    required this.summary,
    this.isImportant = false,
    this.dateStr = '',
    this.sender,
    this.source,
    this.attachmentName,
    this.attachmentUrl,
    this.attachmentsJson = const [],
  });

  /// Parses a notice from JSON, cleaning HTML entities and ignoring empty attachment URLs.
  factory CampusNoticeModel.fromJson(Map<String, dynamic> json) {
    final rawAtts = json['attachmentsJson'];
    // Keep only attachment objects that have a non-empty download URL.
    final atts = rawAtts is List
        ? rawAtts
            .whereType<Map<String, dynamic>>()
            .map(NoticeAttachmentModel.fromJson)
            .where((a) => a.url.isNotEmpty)
            .toList()
        : const <NoticeAttachmentModel>[];
    return CampusNoticeModel(
      id: (json['id'] as String?) ?? '',
      title: cleanAcademicMessageText(json['title'] as String?)
          .ifEmptyFallback('Campus Bulletin'),
      category: (json['category'] as String?) ?? 'General',
      summary: cleanAcademicMessageText(json['summary'] as String?),
      isImportant: json['isImportant'] as bool? ?? false,
      dateStr: (json['dateStr'] as String?) ?? 'Today',
      sender: json['sender'] != null
          ? cleanAcademicMessageText(json['sender'] as String?)
          : null,
      source: json['source'] as String?,
      attachmentName: json['attachmentName'] as String?,
      attachmentUrl: json['attachmentUrl'] as String?,
      attachmentsJson: atts,
    );
  }
}

/// Represents a coursework assignment with submission status, priority, and due date.
class AssignmentModel {
  final String id;
  final String title;
  final String subject;
  final String status; // 'Not Started' | 'In Progress' | 'Submitted' | 'Overdue'
  final String priority; // 'High' | 'Medium' | 'Low'
  final String description;
  final String faculty;
  final String dueDate;
  final String? attachmentUrl;
  final List<String> attachments;

  /// Creates an assignment model.
  const AssignmentModel({
    required this.id,
    required this.title,
    required this.subject,
    this.status = 'Not Started',
    this.priority = 'Medium',
    this.description = '',
    this.faculty = 'Faculty',
    this.dueDate = 'Due soon',
    this.attachmentUrl,
    this.attachments = const [],
  });

  /// Returns a copy of this assignment with an updated `status`.
  AssignmentModel copyWith({String? status}) => AssignmentModel(
        id: id,
        title: title,
        subject: subject,
        status: status ?? this.status,
        priority: priority,
        description: description,
        faculty: faculty,
        dueDate: dueDate,
        attachmentUrl: attachmentUrl,
        attachments: attachments,
      );

  /// Parses an assignment from JSON and cleans HTML entities in text fields.
  factory AssignmentModel.fromJson(Map<String, dynamic> json) {
    final rawAtt = json['attachments'];
    return AssignmentModel(
      id: (json['id'] as String?) ?? '',
      title: cleanAcademicMessageText(json['title'] as String?)
          .ifEmptyFallback('Assignment'),
      subject: (json['subject'] as String?) ?? 'Coursework',
      status: (json['status'] as String?) ?? 'Not Started',
      priority: (json['priority'] as String?) ?? 'Medium',
      description: cleanAcademicMessageText(json['description'] as String?),
      faculty: (json['faculty'] as String?) ?? 'Faculty',
      dueDate: (json['dueDate'] as String?) ?? 'Upcoming',
      attachmentUrl: json['attachmentUrl'] as String?,
      attachments:
          rawAtt is List ? rawAtt.map((e) => e.toString()).toList() : const [],
    );
  }
}

/// Represents a laboratory practical/experiment entry and its completion status.
class PracticalModel {
  final String id;
  final String title;
  final String subject;
  final String labName;
  final String faculty;
  final String dueInDaysText;
  final String? dueDateStr;
  final bool completed;
  final List<String> tags;
  final String? attachmentName;
  final String? attachmentUrl;

  /// Creates a practical experiment model.
  const PracticalModel({
    required this.id,
    required this.title,
    required this.subject,
    this.labName = 'Lab 1',
    this.faculty = 'Faculty In-Charge',
    this.dueInDaysText = 'Due soon',
    this.dueDateStr,
    this.completed = false,
    this.tags = const [],
    this.attachmentName,
    this.attachmentUrl,
  });

  /// Returns a copy of this practical with an updated `completed` flag.
  PracticalModel copyWith({bool? completed}) => PracticalModel(
        id: id,
        title: title,
        subject: subject,
        labName: labName,
        faculty: faculty,
        dueInDaysText: dueInDaysText,
        dueDateStr: dueDateStr,
        completed: completed ?? this.completed,
        tags: tags,
        attachmentName: attachmentName,
        attachmentUrl: attachmentUrl,
      );

  /// Parses a practical entry from JSON.
  factory PracticalModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    return PracticalModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Lab Experiment',
      subject: (json['subject'] as String?) ?? 'Practical',
      labName: (json['labName'] as String?) ?? 'Lab 1',
      faculty: (json['faculty'] as String?) ?? 'Faculty In-Charge',
      dueInDaysText: (json['dueInDaysText'] as String?) ?? 'Due soon',
      dueDateStr: json['dueDateStr'] as String?,
      completed: json['completed'] as bool? ?? false,
      tags: rawTags is List ? rawTags.map((e) => e.toString()).toList() : const [],
      attachmentName: json['attachmentName'] as String?,
      attachmentUrl: json['attachmentUrl'] as String?,
    );
  }
}

/// Represents a scheduled examination (Mid-Sem, End-Sem, quiz, or viva).
class ExamModel {
  final String id;
  final String title;
  final String subject;
  final String type;
  final String dateStr;
  final String timeStr;
  final String room;
  final String? seatInfo;
  final String syllabus;
  final String? attachmentName;
  final String? attachmentUrl;
  final String? source;

  /// Creates an examination schedule entry.
  const ExamModel({
    required this.id,
    required this.title,
    required this.subject,
    this.type = 'Mid-Sem',
    required this.dateStr,
    this.timeStr = '',
    this.room = '',
    this.seatInfo,
    this.syllabus = '',
    this.attachmentName,
    this.attachmentUrl,
    this.source,
  });

  /// Parses an exam record from JSON and sanitizes `title` and `syllabus`.
  factory ExamModel.fromJson(Map<String, dynamic> json) => ExamModel(
        id: (json['id'] as String?) ?? '',
        title: cleanAcademicMessageText(json['title'] as String?)
            .ifEmptyFallback('Examination'),
        subject: (json['subject'] as String?) ?? 'Course',
        type: (json['type'] as String?) ?? 'Theory',
        dateStr: (json['dateStr'] as String?) ?? 'TBA',
        timeStr: (json['timeStr'] as String?) ?? '',
        room: (json['room'] as String?) ?? '',
        seatInfo: json['seatInfo'] as String?,
        syllabus: cleanAcademicMessageText(json['syllabus'] as String?),
        attachmentName: json['attachmentName'] as String?,
        attachmentUrl: json['attachmentUrl'] as String?,
        source: json['source'] as String?,
      );
}

/// Represents a shared study note, slide deck, PYQ, or Drive document link.
class DriveNoteModel {
  final String id;
  final String title;
  final String subject;
  final int semester;
  final String branch;
  final String fileUrl;
  final int downloads;
  final String authorName;
  final String category;

  /// Creates a shared study resource model.
  const DriveNoteModel({
    required this.id,
    required this.title,
    required this.subject,
    this.semester = 1,
    this.branch = 'CSE',
    required this.fileUrl,
    this.downloads = 0,
    this.authorName = 'Faculty / Peer',
    this.category = 'Notes',
  });

  /// Returns a copy of this note with an updated `downloads` count.
  DriveNoteModel copyWith({int? downloads}) => DriveNoteModel(
        id: id,
        title: title,
        subject: subject,
        semester: semester,
        branch: branch,
        fileUrl: fileUrl,
        downloads: downloads ?? this.downloads,
        authorName: authorName,
        category: category,
      );

  /// Parses a note from JSON, unpacking the author name and inferring a resource
  /// category from the title when the server omits `category`.
  factory DriveNoteModel.fromJson(Map<String, dynamic> json) {
    final author = json['author'];
    final authorName = author is Map<String, dynamic>
        ? (author['fullName'] as String?) ?? 'Faculty / Peer'
        : 'Faculty / Peer';
    final rawTitle = (json['title'] as String?) ?? 'Study Note';
    final explicitCat = (json['category'] as String?)?.trim() ?? '';
    String resolvedCat = explicitCat;
    // Infer a friendly bucket from title keywords when no explicit category exists.
    if (resolvedCat.isEmpty) {
      final lower = rawTitle.toLowerCase();
      if (lower.contains('pyq') || lower.contains('question') || lower.contains('exam')) {
        resolvedCat = 'Question Papers';
      } else if (lower.contains('lab') || lower.contains('practical')) {
        resolvedCat = 'Practicals';
      } else if (lower.contains('assign') || lower.contains('sheet')) {
        resolvedCat = 'Assignments';
      } else if (lower.contains('lec') || lower.contains('slide') || lower.contains('ppt')) {
        resolvedCat = 'Lectures';
      } else {
        resolvedCat = 'Notes';
      }
    }
    return DriveNoteModel(
      id: (json['id'] as String?) ?? '',
      title: rawTitle,
      subject: (json['subject'] as String?) ?? 'General',
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      branch: (json['branch'] as String?) ?? 'CSE',
      fileUrl: (json['fileUrl'] as String?) ?? '',
      downloads: (json['downloads'] as num?)?.toInt() ?? 0,
      authorName: authorName,
      category: resolvedCat,
    );
  }
}

/// Represents a personal student to-do item in the Academic Planner.
class AcademicTaskModel {
  final String id;
  final String title;
  final String category;
  final String? dueDate;
  final bool isCompleted;
  final String priority;

  /// Creates an academic task model.
  const AcademicTaskModel({
    required this.id,
    required this.title,
    this.category = 'Academic',
    this.dueDate,
    this.isCompleted = false,
    this.priority = 'NORMAL',
  });

  /// Returns a copy of this task with an updated `isCompleted` flag.
  AcademicTaskModel copyWith({bool? isCompleted}) => AcademicTaskModel(
        id: id,
        title: title,
        category: category,
        dueDate: dueDate,
        isCompleted: isCompleted ?? this.isCompleted,
        priority: priority,
      );

  /// Parses a personal task from JSON.
  factory AcademicTaskModel.fromJson(Map<String, dynamic> json) =>
      AcademicTaskModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Task',
        category: (json['category'] as String?) ?? 'Academic',
        dueDate: json['dueDate'] as String?,
        isCompleted: json['isCompleted'] as bool? ?? false,
        priority: (json['priority'] as String?) ?? 'NORMAL',
      );
}

/// Represents a peer Q&A discussion question in the Academics forum.
class QuestionForumModel {
  final String id;
  final String title;
  final String subject;
  final String description;
  final String authorName;

  /// Creates a forum question model.
  const QuestionForumModel({
    required this.id,
    required this.title,
    required this.subject,
    required this.description,
    this.authorName = 'Student',
  });

  /// Parses a forum question from JSON, extracting the nested author's full name.
  factory QuestionForumModel.fromJson(Map<String, dynamic> json) {
    final author = json['author'];
    final authorName = author is Map<String, dynamic>
        ? (author['fullName'] as String?) ?? 'Student'
        : 'Student';
    return QuestionForumModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Question',
      subject: (json['subject'] as String?) ?? 'General',
      description: (json['description'] as String?) ?? '',
      authorName: authorName,
    );
  }
}

/// Represents a campus seminar, club meetup, workshop, or cultural event.
class CampusEventModel {
  final String id;
  final String title;
  final String category;
  final String description;
  final String dateTimeStr;
  final String venue;
  final String organizer;
  final int registeredCount;
  final bool isInterested;
  final String? attachmentName;
  final String? attachmentUrl;
  final String? source;

  /// Creates a campus event model.
  const CampusEventModel({
    required this.id,
    required this.title,
    this.category = 'Club',
    required this.description,
    required this.dateTimeStr,
    required this.venue,
    this.organizer = 'Campus Community',
    this.registeredCount = 0,
    this.isInterested = false,
    this.attachmentName,
    this.attachmentUrl,
    this.source,
  });

  /// Parses a campus event from JSON.
  factory CampusEventModel.fromJson(Map<String, dynamic> json) => CampusEventModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Campus Event',
        category: (json['category'] as String?) ?? 'Club',
        description: (json['description'] as String?) ?? '',
        dateTimeStr: (json['dateTimeStr'] as String?) ?? 'Upcoming',
        venue: (json['venue'] as String?) ?? 'Campus',
        organizer: (json['organizer'] as String?) ?? 'Campus Community',
        registeredCount: (json['registeredCount'] as num?)?.toInt() ?? 0,
        isInterested: json['isInterested'] as bool? ?? false,
        attachmentName: json['attachmentName'] as String?,
        attachmentUrl: json['attachmentUrl'] as String?,
        source: json['source'] as String?,
      );
}

/// Represents a faculty member entry in the campus directory.
class FacultyModel {
  final String id;
  final String name;
  final String department;
  final String cabin;
  final String officeHours;
  final String email;

  /// Creates a faculty directory model.
  const FacultyModel({
    required this.id,
    required this.name,
    required this.department,
    this.cabin = 'Main Block',
    this.officeHours = 'By appointment',
    this.email = '',
  });

  /// Parses a faculty directory entry from JSON.
  factory FacultyModel.fromJson(Map<String, dynamic> json) => FacultyModel(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Faculty Member',
        department: (json['department'] as String?) ?? 'Academics',
        cabin: (json['cabin'] as String?) ?? 'Main Block',
        officeHours: (json['officeHours'] as String?) ?? 'By appointment',
        email: (json['email'] as String?) ?? '',
      );
}

/// Represents a campus lost-and-found report and its claim status.
class LostFoundModel {
  final String id;
  final String title;
  final String location;
  final String status; // 'Found' | 'Lost' | 'Claimed'
  final String reportedDate;
  final String category;
  final String? description;
  final String? photoUrl;
  final String? reporterName;
  final String? reporterContact;
  final String? reporterDetails;
  final String? claimedByName;

  /// Creates a lost-and-found item report.
  const LostFoundModel({
    required this.id,
    required this.title,
    required this.location,
    this.status = 'Found',
    this.reportedDate = 'Recently',
    this.category = 'Other',
    this.description,
    this.photoUrl,
    this.reporterName,
    this.reporterContact,
    this.reporterDetails,
    this.claimedByName,
  });

  /// Returns a copy of this report with an updated `status`.
  LostFoundModel copyWith({String? status}) => LostFoundModel(
        id: id,
        title: title,
        location: location,
        status: status ?? this.status,
        reportedDate: reportedDate,
        category: category,
        description: description,
        photoUrl: photoUrl,
        reporterName: reporterName,
        reporterContact: reporterContact,
        reporterDetails: reporterDetails,
        claimedByName: claimedByName,
      );

  /// Parses a lost-and-found item from JSON.
  factory LostFoundModel.fromJson(Map<String, dynamic> json) => LostFoundModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Item',
        location: (json['location'] as String?) ?? 'Campus',
        status: (json['status'] as String?) ?? 'Found',
        reportedDate: (json['reportedDate'] as String?) ?? 'Recently',
        category: (json['category'] as String?) ?? 'Other',
        description: json['description'] as String?,
        photoUrl: json['photoUrl'] as String?,
        reporterName: json['reporterName'] as String?,
        reporterContact: json['reporterContact'] as String?,
        reporterDetails: json['reporterDetails'] as String?,
        claimedByName: json['claimedByName'] as String?,
      );
}

/// Represents a course in the active branch/semester subjects catalog,
/// including syllabus progress and linked assignments/notes/exams.
class SubjectCatalogModel {
  final String id;
  final String code;
  final String name;
  final String branch;
  final int semester;
  final int credits;
  final String faculty;
  final String? room;
  final int weeklyHours;
  final int syllabusTotal;
  final int syllabusDone;
  final int assignmentsCount;
  final int notesCount;
  final int? attendancePct;
  final String? nextExam;

  /// Creates a subject catalog entry.
  const SubjectCatalogModel({
    required this.id,
    required this.code,
    required this.name,
    this.branch = 'CSE',
    this.semester = 1,
    this.credits = 4,
    this.faculty = 'Faculty Assigned',
    this.room,
    this.weeklyHours = 4,
    this.syllabusTotal = 4,
    this.syllabusDone = 1,
    this.assignmentsCount = 0,
    this.notesCount = 0,
    this.attendancePct,
    this.nextExam,
  });

  /// Parses a subject entry from JSON, honoring manual credit overrides while
  /// normalizing auto-imported courses via `computeIiitSubjectCredits`.
  factory SubjectCatalogModel.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] as String?) ?? 'Course';
    final code = (json['code'] as String?) ?? '';
    final weeklyHours = (json['weeklyHours'] as num?)?.toInt() ?? 4;
    final source = (json['source'] as String?) ?? 'manual';
    final rawCredits = (json['credits'] as num?)?.toInt();
    // Preserve user-entered credits for manual subjects; otherwise infer IIIT rules.
    final effectiveCredits = source == 'manual' && rawCredits != null
        ? rawCredits
        : computeIiitSubjectCredits(name, code: code, weeklyHours: weeklyHours);
    return SubjectCatalogModel(
      id: (json['id'] as String?) ?? '',
      code: code,
      name: name,
      branch: (json['branch'] as String?) ?? 'CSE',
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      credits: effectiveCredits,
      faculty: (json['faculty'] as String?) ?? 'Faculty Assigned',
      room: json['room'] as String?,
      weeklyHours: weeklyHours,
      syllabusTotal: (json['syllabusTotal'] as num?)?.toInt() ?? 4,
      syllabusDone: (json['syllabusDone'] as num?)?.toInt() ?? 0,
      assignmentsCount: (json['assignmentsCount'] as num?)?.toInt() ?? 0,
      notesCount: (json['notesCount'] as num?)?.toInt() ?? 0,
      attendancePct: (json['attendancePct'] as num?)?.toInt(),
      nextExam: json['nextExam'] as String?,
    );
  }
}

/// Convenience helper to replace blank or whitespace-only titles after HTML cleaning.
extension _EmptyStringFallback on String {
  /// Returns `fallback` when this string is empty after trimming.
  String ifEmptyFallback(String fallback) => trim().isEmpty ? fallback : this;
}

/// Comprehensive 10-section student profile covering identity, contact,
/// academic enrollment, ID-card verification, portfolio, career preferences,
/// and privacy controls.
class StudentProfileFullModel {
  final String userId;
  final String fullName;
  final String? avatarUrl;
  final String? coverBannerUrl;
  final String bannerPreset;
  final String? headline;
  final String? bio;
  final String? phone;
  final String? personalEmail;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final List<String> languages;
  final String? universityName;
  final String? department;
  final String? degree;
  final String branch;
  final int semester;
  final String? academicYear;
  final String? section;
  final String? enrollmentNumber;
  final int? admissionYear;
  final int? graduationYear;
  final double? cgpa;
  final String? facultyMentor;
  final String? idCardFrontUrl;
  final String? idCardBackUrl;
  final Map<String, dynamic>? ocrExtractedJson;
  final String verificationStatus;
  final String? verificationNotes;
  final Map<String, dynamic> skillsJson;
  final List<Map<String, dynamic>> portfolioJson;
  final List<Map<String, dynamic>> experienceJson;
  final List<Map<String, dynamic>> achievementsJson;
  final Map<String, dynamic> socialLinksJson;
  final String? resumeUrl;
  final String? resumeFileName;
  final List<String> careerInterests;
  final Map<String, dynamic> jobPreferencesJson;
  final String availability;
  final String profileVisibility;
  final bool showContactDetails;
  final bool showAddress;
  final bool showAcademicDetails;
  final bool showCgpa;
  final bool allowResumeDownload;
  final bool allowPublicPreview;
  final int completenessScore;
  final String? accountEmail;

  /// Creates a full student profile model.
  const StudentProfileFullModel({
    required this.userId,
    required this.fullName,
    this.avatarUrl,
    this.coverBannerUrl,
    this.bannerPreset = 'aurora-teal',
    this.headline,
    this.bio,
    this.phone,
    this.personalEmail,
    this.address,
    this.city,
    this.state,
    this.country,
    this.languages = const ['English'],
    this.universityName,
    this.department,
    this.degree,
    this.branch = 'CSE',
    this.semester = 1,
    this.academicYear,
    this.section,
    this.enrollmentNumber,
    this.admissionYear,
    this.graduationYear,
    this.cgpa,
    this.facultyMentor,
    this.idCardFrontUrl,
    this.idCardBackUrl,
    this.ocrExtractedJson,
    this.verificationStatus = 'UNVERIFIED',
    this.verificationNotes,
    this.skillsJson = const {},
    this.portfolioJson = const [],
    this.experienceJson = const [],
    this.achievementsJson = const [],
    this.socialLinksJson = const {},
    this.resumeUrl,
    this.resumeFileName,
    this.careerInterests = const [],
    this.jobPreferencesJson = const {},
    this.availability = 'OPEN_TO_OPPORTUNITIES',
    this.profileVisibility = 'CAMPUS_ONLY',
    this.showContactDetails = false,
    this.showAddress = false,
    this.showAcademicDetails = true,
    this.showCgpa = false,
    this.allowResumeDownload = true,
    this.allowPublicPreview = true,
    this.completenessScore = 20,
    this.accountEmail,
  });

  /// Parses the full student profile payload from JSON, safely defaulting
  /// nested maps, lists, and privacy booleans when optional fields are absent.
  factory StudentProfileFullModel.fromJson(Map<String, dynamic> json) {
    // Safely convert dynamic JSON arrays into typed `List<Map<String, dynamic>>`.
    List<Map<String, dynamic>> mapList(dynamic raw) => raw is List
        ? raw.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];

    final acct = json['account'];
    return StudentProfileFullModel(
      userId: (json['userId'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? '',
      avatarUrl: json['avatarUrl'] as String?,
      coverBannerUrl: json['coverBannerUrl'] as String?,
      bannerPreset: (json['bannerPreset'] as String?) ?? 'aurora-teal',
      headline: json['headline'] as String?,
      bio: json['bio'] as String?,
      phone: json['phone'] as String?,
      personalEmail: json['personalEmail'] as String?,
      address: json['address'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      country: json['country'] as String?,
      languages: json['languages'] is List
          ? (json['languages'] as List).map((e) => e.toString()).toList()
          : const ['English'],
      universityName: json['universityName'] as String?,
      department: json['department'] as String?,
      degree: json['degree'] as String?,
      branch: (json['branch'] as String?) ?? 'CSE',
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      academicYear: json['academicYear'] as String?,
      section: json['section'] as String?,
      enrollmentNumber: json['enrollmentNumber'] as String?,
      admissionYear: (json['admissionYear'] as num?)?.toInt(),
      graduationYear: (json['graduationYear'] as num?)?.toInt(),
      cgpa: (json['cgpa'] as num?)?.toDouble(),
      facultyMentor: json['facultyMentor'] as String?,
      idCardFrontUrl: json['idCardFrontUrl'] as String?,
      idCardBackUrl: json['idCardBackUrl'] as String?,
      ocrExtractedJson: json['ocrExtractedJson'] is Map<String, dynamic>
          ? json['ocrExtractedJson'] as Map<String, dynamic>
          : null,
      verificationStatus:
          (json['verificationStatus'] as String?) ?? 'UNVERIFIED',
      verificationNotes: json['verificationNotes'] as String?,
      skillsJson: json['skillsJson'] is Map<String, dynamic>
          ? json['skillsJson'] as Map<String, dynamic>
          : <String, dynamic>{},
      portfolioJson: mapList(json['portfolioJson']),
      experienceJson: mapList(json['experienceJson']),
      achievementsJson: mapList(json['achievementsJson']),
      socialLinksJson: json['socialLinksJson'] is Map<String, dynamic>
          ? json['socialLinksJson'] as Map<String, dynamic>
          : <String, dynamic>{},
      resumeUrl: json['resumeUrl'] as String?,
      resumeFileName: json['resumeFileName'] as String?,
      careerInterests: json['careerInterests'] is List
          ? (json['careerInterests'] as List).map((e) => e.toString()).toList()
          : const [],
      jobPreferencesJson: json['jobPreferencesJson'] is Map<String, dynamic>
          ? json['jobPreferencesJson'] as Map<String, dynamic>
          : <String, dynamic>{},
      availability:
          (json['availability'] as String?) ?? 'OPEN_TO_OPPORTUNITIES',
      profileVisibility:
          (json['profileVisibility'] as String?) ?? 'CAMPUS_ONLY',
      showContactDetails: json['showContactDetails'] as bool? ?? false,
      showAddress: json['showAddress'] as bool? ?? false,
      showAcademicDetails: json['showAcademicDetails'] as bool? ?? true,
      showCgpa: json['showCgpa'] as bool? ?? false,
      allowResumeDownload: json['allowResumeDownload'] as bool? ?? true,
      allowPublicPreview: json['allowPublicPreview'] as bool? ?? true,
      completenessScore: (json['completenessScore'] as num?)?.toInt() ?? 20,
      accountEmail: acct is Map<String, dynamic> ? acct['email'] as String? : null,
    );
  }
}

/// Represents a campus support ticket or grievance filed by a student.
class ComplaintModel {
  final String id;
  final String title;
  final String description;
  final String category; // 'Hostel' | 'Mess' | 'Academics'
  final String status; // 'PENDING' | 'UNDER_REVIEW' | 'RESOLVED'
  final String authorName;

  /// Creates a complaint/grievance model.
  const ComplaintModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    this.status = 'PENDING',
    this.authorName = 'Student',
  });

  /// Returns a copy of this complaint with an updated `status`.
  ComplaintModel copyWith({String? status}) => ComplaintModel(
        id: id,
        title: title,
        description: description,
        category: category,
        status: status ?? this.status,
        authorName: authorName,
      );

  /// Parses a complaint record from JSON, unpacking the nested author's name.
  factory ComplaintModel.fromJson(Map<String, dynamic> json) {
    final author = json['author'];
    final authorName = author is Map<String, dynamic>
        ? (author['fullName'] as String?) ?? 'Student'
        : 'Student';
    return ComplaintModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Issue',
      description: (json['description'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'Academics',
      status: (json['status'] as String?) ?? 'PENDING',
      authorName: authorName,
    );
  }
}

/// Aggregated summary metrics displayed on the Academics overview header/cards.
class AcademicOverviewModel {
  final int avgAttendance;
  final int coursesTracked;
  final int pendingAssignments;
  final int openTasks;
  final int upcomingExams;
  final int pendingPracticals;
  final int totalNotices;
  final int totalEvents;
  final int openComplaints;

  /// Creates an academic overview summary snapshot.
  const AcademicOverviewModel({
    this.avgAttendance = 100,
    this.coursesTracked = 0,
    this.pendingAssignments = 0,
    this.openTasks = 0,
    this.upcomingExams = 0,
    this.pendingPracticals = 0,
    this.totalNotices = 0,
    this.totalEvents = 0,
    this.openComplaints = 0,
  });

  /// Parses aggregated overview counters from JSON.
  factory AcademicOverviewModel.fromJson(Map<String, dynamic> json) =>
      AcademicOverviewModel(
        avgAttendance: (json['avgAttendance'] as num?)?.toInt() ?? 100,
        coursesTracked: (json['coursesTracked'] as num?)?.toInt() ?? 0,
        pendingAssignments: (json['pendingAssignments'] as num?)?.toInt() ?? 0,
        openTasks: (json['openTasks'] as num?)?.toInt() ?? 0,
        upcomingExams: (json['upcomingExams'] as num?)?.toInt() ?? 0,
        pendingPracticals: (json['pendingPracticals'] as num?)?.toInt() ?? 0,
        totalNotices: (json['totalNotices'] as num?)?.toInt() ?? 0,
        totalEvents: (json['totalEvents'] as num?)?.toInt() ?? 0,
        openComplaints: (json['openComplaints'] as num?)?.toInt() ?? 0,
      );
}

/// Computes overall attendance percentage across `records`, weighted by total
/// classes held (or falling back to a simple mean when class counts are zero).
int computeOverallAttendancePct(List<AttendanceSubjectModel> records) {
  if (records.isEmpty) return 0;
  int totalAttended = 0;
  int totalHeld = 0;
  for (final r in records) {
    totalAttended += r.attended;
    totalHeld += r.totalClasses;
  }
  // Prefer class-weighted percentage whenever at least one class was held.
  if (totalHeld > 0) {
    return ((totalAttended / totalHeld) * 100).round();
  }
  // Fallback: average per-subject percentages when raw class counts are unavailable.
  final avg = records.fold<int>(0, (sum, r) => sum + r.attendancePct) /
      records.length;
  return avg.round();
}
