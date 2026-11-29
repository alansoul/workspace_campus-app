class TimetableSlotModel {
  final String id;
  final String subjectName;
  final String code;
  final String type;
  final String startTime;
  final String endTime;
  final String room;
  final String faculty;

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

class TimetableDayModel {
  final String day;
  final String dateStr;
  final bool isToday;
  final List<TimetableSlotModel> slots;

  const TimetableDayModel({
    required this.day,
    this.dateStr = '',
    this.isToday = false,
    this.slots = const [],
  });

  factory TimetableDayModel.fromJson(Map<String, dynamic> json) {
    final rawSlots = json['slots'];
    final parsedSlots = rawSlots is List
        ? rawSlots
            .whereType<Map<String, dynamic>>()
            .map(TimetableSlotModel.fromJson)
            .toList()
        : const <TimetableSlotModel>[];
    return TimetableDayModel(
      day: (json['day'] as String?) ?? 'Day',
      dateStr: (json['dateStr'] as String?) ?? '',
      isToday: json['isToday'] as bool? ?? false,
      slots: parsedSlots,
    );
  }
}

class AttendanceSubjectModel {
  final String subject;
  final int attended;
  final int totalClasses;
  final int attendancePct;
  final String statusText;

  const AttendanceSubjectModel({
    required this.subject,
    required this.attended,
    required this.totalClasses,
    required this.attendancePct,
    this.statusText = '',
  });

  bool get isBelowStatutory75 => attendancePct < 75;

  /// Number of consecutive attended classes needed to reach >= 75%.
  int get classesNeededFor75 {
    if (!isBelowStatutory75 || totalClasses <= 0) return 0;
    final raw = (3 * totalClasses - 4 * attended);
    return raw <= 0 ? 0 : raw;
  }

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

class CampusNoticeModel {
  final String id;
  final String title;
  final String category;
  final String summary;
  final bool isImportant;
  final String dateStr;

  const CampusNoticeModel({
    required this.id,
    required this.title,
    this.category = 'General',
    required this.summary,
    this.isImportant = false,
    this.dateStr = '',
  });

  factory CampusNoticeModel.fromJson(Map<String, dynamic> json) {
    return CampusNoticeModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Campus Bulletin',
      category: (json['category'] as String?) ?? 'General',
      summary: (json['summary'] as String?) ?? '',
      isImportant: json['isImportant'] as bool? ?? false,
      dateStr: (json['dateStr'] as String?) ?? 'Today',
    );
  }
}

int computeOverallAttendancePct(List<AttendanceSubjectModel> records) {
  if (records.isEmpty) return 100;
  int totalAttended = 0;
  int totalHeld = 0;
  for (final r in records) {
    totalAttended += r.attended;
    totalHeld += r.totalClasses;
  }
  if (totalHeld > 0) {
    return ((totalAttended / totalHeld) * 100).round();
  }
  final avg = records.fold<int>(0, (sum, r) => sum + r.attendancePct) /
      records.length;
  return avg.round();
}
