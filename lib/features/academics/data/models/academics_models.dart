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

class AssignmentModel {
  final String id;
  final String title;
  final String subject;
  final String status; // 'Not Started' | 'In Progress' | 'Submitted' | 'Overdue'
  final String priority; // 'High' | 'Medium' | 'Low'
  final String description;
  final String faculty;
  final String dueDate;

  const AssignmentModel({
    required this.id,
    required this.title,
    required this.subject,
    this.status = 'Not Started',
    this.priority = 'Medium',
    this.description = '',
    this.faculty = 'Faculty',
    this.dueDate = 'Due soon',
  });

  AssignmentModel copyWith({String? status}) => AssignmentModel(
        id: id,
        title: title,
        subject: subject,
        status: status ?? this.status,
        priority: priority,
        description: description,
        faculty: faculty,
        dueDate: dueDate,
      );

  factory AssignmentModel.fromJson(Map<String, dynamic> json) => AssignmentModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Assignment',
        subject: (json['subject'] as String?) ?? 'Coursework',
        status: (json['status'] as String?) ?? 'Not Started',
        priority: (json['priority'] as String?) ?? 'Medium',
        description: (json['description'] as String?) ?? '',
        faculty: (json['faculty'] as String?) ?? 'Faculty',
        dueDate: (json['dueDate'] as String?) ?? 'Upcoming',
      );
}

class PracticalModel {
  final String id;
  final String title;
  final String subject;
  final String labName;
  final String faculty;
  final String dueInDaysText;
  final bool completed;
  final List<String> tags;

  const PracticalModel({
    required this.id,
    required this.title,
    required this.subject,
    this.labName = 'Lab 1',
    this.faculty = 'Faculty In-Charge',
    this.dueInDaysText = 'Due soon',
    this.completed = false,
    this.tags = const [],
  });

  PracticalModel copyWith({bool? completed}) => PracticalModel(
        id: id,
        title: title,
        subject: subject,
        labName: labName,
        faculty: faculty,
        dueInDaysText: dueInDaysText,
        completed: completed ?? this.completed,
        tags: tags,
      );

  factory PracticalModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    return PracticalModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Lab Experiment',
      subject: (json['subject'] as String?) ?? 'Practical',
      labName: (json['labName'] as String?) ?? 'Lab 1',
      faculty: (json['faculty'] as String?) ?? 'Faculty In-Charge',
      dueInDaysText: (json['dueInDaysText'] as String?) ?? 'Due soon',
      completed: json['completed'] as bool? ?? false,
      tags: rawTags is List ? rawTags.map((e) => e.toString()).toList() : const [],
    );
  }
}

class ExamModel {
  final String id;
  final String title;
  final String subject;
  final String type;
  final String dateStr;
  final String timeStr;
  final String room;
  final String syllabus;

  const ExamModel({
    required this.id,
    required this.title,
    required this.subject,
    this.type = 'Mid-Sem',
    required this.dateStr,
    this.timeStr = '',
    this.room = '',
    this.syllabus = '',
  });

  factory ExamModel.fromJson(Map<String, dynamic> json) => ExamModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Examination',
        subject: (json['subject'] as String?) ?? 'Course',
        type: (json['type'] as String?) ?? 'Theory',
        dateStr: (json['dateStr'] as String?) ?? 'TBA',
        timeStr: (json['timeStr'] as String?) ?? '',
        room: (json['room'] as String?) ?? '',
        syllabus: (json['syllabus'] as String?) ?? '',
      );
}

class DriveNoteModel {
  final String id;
  final String title;
  final String subject;
  final int semester;
  final String branch;
  final String fileUrl;
  final int downloads;
  final String authorName;

  const DriveNoteModel({
    required this.id,
    required this.title,
    required this.subject,
    this.semester = 1,
    this.branch = 'CSE',
    required this.fileUrl,
    this.downloads = 0,
    this.authorName = 'Faculty / Peer',
  });

  DriveNoteModel copyWith({int? downloads}) => DriveNoteModel(
        id: id,
        title: title,
        subject: subject,
        semester: semester,
        branch: branch,
        fileUrl: fileUrl,
        downloads: downloads ?? this.downloads,
        authorName: authorName,
      );

  factory DriveNoteModel.fromJson(Map<String, dynamic> json) {
    final author = json['author'];
    final authorName = author is Map<String, dynamic>
        ? (author['fullName'] as String?) ?? 'Faculty / Peer'
        : 'Faculty / Peer';
    return DriveNoteModel(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Study Note',
      subject: (json['subject'] as String?) ?? 'General',
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      branch: (json['branch'] as String?) ?? 'CSE',
      fileUrl: (json['fileUrl'] as String?) ?? '',
      downloads: (json['downloads'] as num?)?.toInt() ?? 0,
      authorName: authorName,
    );
  }
}

class AcademicTaskModel {
  final String id;
  final String title;
  final String category;
  final String? dueDate;
  final bool isCompleted;
  final String priority;

  const AcademicTaskModel({
    required this.id,
    required this.title,
    this.category = 'Academic',
    this.dueDate,
    this.isCompleted = false,
    this.priority = 'NORMAL',
  });

  AcademicTaskModel copyWith({bool? isCompleted}) => AcademicTaskModel(
        id: id,
        title: title,
        category: category,
        dueDate: dueDate,
        isCompleted: isCompleted ?? this.isCompleted,
        priority: priority,
      );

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

class QuestionForumModel {
  final String id;
  final String title;
  final String subject;
  final String description;
  final String authorName;

  const QuestionForumModel({
    required this.id,
    required this.title,
    required this.subject,
    required this.description,
    this.authorName = 'Student',
  });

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
  });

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
      );
}

class FacultyModel {
  final String id;
  final String name;
  final String department;
  final String cabin;
  final String officeHours;
  final String email;

  const FacultyModel({
    required this.id,
    required this.name,
    required this.department,
    this.cabin = 'Main Block',
    this.officeHours = 'By appointment',
    this.email = '',
  });

  factory FacultyModel.fromJson(Map<String, dynamic> json) => FacultyModel(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Faculty Member',
        department: (json['department'] as String?) ?? 'Academics',
        cabin: (json['cabin'] as String?) ?? 'Main Block',
        officeHours: (json['officeHours'] as String?) ?? 'By appointment',
        email: (json['email'] as String?) ?? '',
      );
}

class LostFoundModel {
  final String id;
  final String title;
  final String location;
  final String status; // 'Found' | 'Lost' | 'Claimed'
  final String reportedDate;

  const LostFoundModel({
    required this.id,
    required this.title,
    required this.location,
    this.status = 'Found',
    this.reportedDate = 'Recently',
  });

  LostFoundModel copyWith({String? status}) => LostFoundModel(
        id: id,
        title: title,
        location: location,
        status: status ?? this.status,
        reportedDate: reportedDate,
      );

  factory LostFoundModel.fromJson(Map<String, dynamic> json) => LostFoundModel(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Item',
        location: (json['location'] as String?) ?? 'Campus',
        status: (json['status'] as String?) ?? 'Found',
        reportedDate: (json['reportedDate'] as String?) ?? 'Recently',
      );
}

class ComplaintModel {
  final String id;
  final String title;
  final String description;
  final String category; // 'Hostel' | 'Mess' | 'Academics'
  final String status; // 'PENDING' | 'UNDER_REVIEW' | 'RESOLVED'
  final String authorName;

  const ComplaintModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    this.status = 'PENDING',
    this.authorName = 'Student',
  });

  ComplaintModel copyWith({String? status}) => ComplaintModel(
        id: id,
        title: title,
        description: description,
        category: category,
        status: status ?? this.status,
        authorName: authorName,
      );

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
