import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../models/academics_models.dart';

final academicsServiceProvider = ChangeNotifierProvider<AcademicsService>((ref) {
  return AcademicsService(dio: ref.watch(apiClientProvider));
});

class AcademicsService extends ChangeNotifier {
  final Dio dio;
  bool _disposed = false;
  String? lastUploadError;

  String selectedBranch = 'CSE';
  int selectedSemester = 1;
  String selectedBatch = 'All';
  String roomNo = 'Room 138';

  List<TimetableDayModel> timetable = const [];
  List<AttendanceSubjectModel> attendance = const [];
  List<CampusNoticeModel> notices = const [];
  List<AssignmentModel> assignments = const [];
  List<PracticalModel> practicals = const [];
  List<ExamModel> exams = const [];
  List<DriveNoteModel> notes = const [];
  List<AcademicTaskModel> tasks = const [];
  List<CampusEventModel> events = const [];
  List<QuestionForumModel> questions = const [];
  List<FacultyModel> facultyList = const [];
  List<LostFoundModel> lostItems = const [];
  List<ComplaintModel> complaints = const [];
  AcademicOverviewModel overview = const AcademicOverviewModel();

  bool gmailConnected = false;
  String? gmailEmail;
  bool driveConnected = false;
  String? driveEmail;
  List<String> expectedDomains = const [];
  List<SubjectCatalogModel> subjectsCatalog = const [];
  StudentProfileFullModel? studentProfile;
  String? lastSyncStatus;

  bool isLoading = false;
  String? errorMessage;

  AcademicsService({
    required this.dio,
    bool autoInit = true,
  }) {
    if (autoInit && !_isWidgetTestEnvironment()) {
      fetchAll();
    }
  }

  static bool _isWidgetTestEnvironment() {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return true;
    }
  }

  List<T> _parseList<T>(dynamic raw, T Function(Map<String, dynamic>) mapper) {
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().map(mapper).toList();
    }
    if (raw is Map<String, dynamic> && raw['data'] is List) {
      return (raw['data'] as List)
          .whereType<Map<String, dynamic>>()
          .map(mapper)
          .toList();
    }
    return const [];
  }

  String _extractDioError(Object error, String fallback) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
    }
    return fallback;
  }

  Future<Response<dynamic>?> _safeGet(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    try {
      return await dio.get<dynamic>(path, queryParameters: query);
    } catch (_) {
      return null;
    }
  }

  Future<void> fetchAll() async {
    isLoading = true;
    errorMessage = null;
    _safeNotify();

    try {
      final coreResults = await Future.wait([
        _safeGet(
          ApiEndpoints.timetable,
          query: {
            'branch': selectedBranch,
            'semester': selectedSemester,
            if (selectedBatch != 'All') 'batch': selectedBatch,
          },
        ),
        _safeGet(ApiEndpoints.attendance),
        _safeGet(ApiEndpoints.notices),
      ]);

      final ttData = coreResults[0]?.data;
      if (ttData is Map<String, dynamic>) {
        final rawSchedule = ttData['schedule'];
        if (rawSchedule is List) {
          timetable = rawSchedule
              .whereType<Map<String, dynamic>>()
              .map(TimetableDayModel.fromJson)
              .toList();
        }
        final room = ttData['roomNo'] as String?;
        if (room != null && room.isNotEmpty) {
          roomNo = room;
        }
      }

      if (coreResults[1]?.data != null) {
        attendance = _parseList(
          coreResults[1]!.data,
          AttendanceSubjectModel.fromJson,
        );
      }

      if (coreResults[2]?.data != null) {
        notices = _parseList(
          coreResults[2]!.data,
          CampusNoticeModel.fromJson,
        );
      }

      // Parallel fetch of complete PostgreSQL university workspace
      final extResults = await Future.wait([
        _safeGet(ApiEndpoints.assignments),
        _safeGet(ApiEndpoints.practicals),
        _safeGet(ApiEndpoints.exams),
        _safeGet(ApiEndpoints.notes),
        _safeGet(ApiEndpoints.tasks),
        _safeGet(ApiEndpoints.events),
        _safeGet(ApiEndpoints.questions),
        _safeGet(ApiEndpoints.resources),
        _safeGet(ApiEndpoints.complaints),
        _safeGet(ApiEndpoints.academicSummary),
        _safeGet(ApiEndpoints.gmailStatus),
      ]);

      if (extResults[0]?.data != null) {
        assignments = _parseList(extResults[0]!.data, AssignmentModel.fromJson);
      }
      if (extResults[1]?.data != null) {
        practicals = _parseList(extResults[1]!.data, PracticalModel.fromJson);
      }
      if (extResults[2]?.data != null) {
        exams = _parseList(extResults[2]!.data, ExamModel.fromJson);
      }
      if (extResults[3]?.data != null) {
        notes = _parseList(extResults[3]!.data, DriveNoteModel.fromJson);
      }
      if (extResults[4]?.data != null) {
        tasks = _parseList(extResults[4]!.data, AcademicTaskModel.fromJson);
      }
      if (extResults[5]?.data != null) {
        events = _parseList(extResults[5]!.data, CampusEventModel.fromJson);
      }
      if (extResults[6]?.data != null) {
        questions = _parseList(extResults[6]!.data, QuestionForumModel.fromJson);
      }
      final resData = extResults[7]?.data;
      if (resData is Map<String, dynamic>) {
        facultyList = _parseList(resData['faculty'], FacultyModel.fromJson);
        lostItems = _parseList(resData['lostItems'], LostFoundModel.fromJson);
      }
      if (extResults[8]?.data != null) {
        complaints = _parseList(extResults[8]!.data, ComplaintModel.fromJson);
      }
      final sumData = extResults[9]?.data;
      if (sumData is Map<String, dynamic>) {
        overview = AcademicOverviewModel.fromJson(sumData);
      }
      final gmailData = extResults[10]?.data;
      if (gmailData is Map<String, dynamic>) {
        gmailConnected = gmailData['connected'] as bool? ?? false;
        gmailEmail = gmailData['email'] as String?;
        if (gmailData['expectedDomains'] is List) {
          expectedDomains = (gmailData['expectedDomains'] as List)
              .map((e) => e.toString())
              .toList();
        }
      }
      // Load Drive status, live subjects, and 10-section student profile in parallel
      await Future.wait([
        fetchDriveStatus(),
        fetchSubjectsCatalog(),
        fetchMyStudentProfile(),
      ]);
    } catch (_) {
      errorMessage = 'Could not sync live academic data. Pull down to retry.';
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  Future<void> updateMatrix({String? branch, int? semester, String? batch}) async {
    if (branch != null) selectedBranch = branch;
    if (semester != null) selectedSemester = semester;
    if (batch != null) selectedBatch = batch;
    await fetchAll();
  }

  // --- ATTENDANCE ---
  Future<void> logClassAttendance(String subjectName, bool attended) async {
    final exists = attendance.any((item) => item.subject == subjectName);
    if (exists) {
      attendance = attendance.map((item) {
        if (item.subject != subjectName) return item;
        final nextAttended = item.attended + (attended ? 1 : 0);
        final nextTotal = item.totalClasses + 1;
        final nextPct =
            nextTotal > 0 ? ((nextAttended / nextTotal) * 100).round() : 100;
        return item.copyWith(
          attended: nextAttended,
          totalClasses: nextTotal,
          attendancePct: nextPct,
        );
      }).toList();
    } else {
      attendance = [
        ...attendance,
        AttendanceSubjectModel(
          subject: subjectName,
          attended: attended ? 1 : 0,
          totalClasses: 1,
          attendancePct: attended ? 100 : 0,
        ),
      ];
    }
    _safeNotify();

    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.logAttendance,
        data: {'subjectName': subjectName, 'attended': attended},
      );
      if (res.data is Map<String, dynamic>) {
        final serverItem =
            AttendanceSubjectModel.fromJson(res.data as Map<String, dynamic>);
        attendance = attendance
            .map((i) => i.subject == serverItem.subject ? serverItem : i)
            .toList();
        _safeNotify();
      }
    } catch (_) {
      await fetchAll();
    }
  }

  Future<String?> adjustAttendance({
    required String subjectName,
    required int attended,
    required int total,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.adjustAttendance,
        data: {
          'subjectName': subjectName.trim(),
          'attended': attended,
          'total': total,
        },
      );
      if (res.data is Map<String, dynamic>) {
        final item =
            AttendanceSubjectModel.fromJson(res.data as Map<String, dynamic>);
        final exists = attendance.any((a) => a.subject == item.subject);
        attendance = exists
            ? attendance.map((a) => a.subject == item.subject ? item : a).toList()
            : [item, ...attendance];
        _safeNotify();
        return null;
      }
      return 'Could not save attendance.';
    } catch (e) {
      return _extractDioError(e, 'Could not adjust attendance.');
    }
  }

  Future<void> deleteAttendance(String subjectName) async {
    attendance = attendance.where((a) => a.subject != subjectName).toList();
    _safeNotify();
    try {
      await dio.delete<void>(ApiEndpoints.deleteAttendance(subjectName));
    } catch (_) {
      await fetchAll();
    }
  }

  // --- NOTICES & EMAIL SYNC ---
  Future<String?> createNotice({
    required String title,
    required String summary,
    String category = 'Academic',
    bool isImportant = false,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.notices,
        data: {
          'title': title.trim(),
          'summary': summary.trim(),
          'category': category,
          'isImportant': isImportant,
        },
      );
      if (res.data is Map<String, dynamic>) {
        notices = [
          CampusNoticeModel.fromJson(res.data as Map<String, dynamic>),
          ...notices,
        ];
        _safeNotify();
        return null;
      }
      return 'Unexpected response creating notice.';
    } catch (e) {
      return _extractDioError(e, 'Could not post campus notice.');
    }
  }

  Future<String> runGmailInboxSync() async {
    try {
      final res = await dio.post<dynamic>(ApiEndpoints.emailSyncRun, data: {});
      final data = res.data;
      if (data is Map<String, dynamic>) {
        if (data['success'] == true) {
          final count = (data['scannedCount'] as num?)?.toInt() ?? 0;
          final pdfs = (data['pdfDownloadedCount'] as num?)?.toInt() ?? 0;
          lastSyncStatus =
              'Synced $count campus emails from Gmail ($pdfs PDFs saved)';
          await fetchAll();
          _safeNotify();
          return lastSyncStatus!;
        }
        return (data['message'] as String?) ??
            'Connect Gmail in Web Plugins to sync campus inbox.';
      }
      return 'Unable to sync Gmail right now.';
    } catch (e) {
      return _extractDioError(e, 'Unable to reach Gmail sync endpoint.');
    }
  }

  // --- ASSIGNMENTS ---
  Future<String?> createAssignment({
    required String title,
    required String subject,
    required String dueDate,
    String priority = 'Medium',
    String description = '',
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.assignments,
        data: {
          'title': title.trim(),
          'subject': subject.trim(),
          'dueDate': dueDate.trim(),
          'priority': priority,
          'description': description.trim(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        assignments = [
          AssignmentModel.fromJson(res.data as Map<String, dynamic>),
          ...assignments,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not save assignment.';
    } catch (e) {
      return _extractDioError(e, 'Failed to create assignment.');
    }
  }

  Future<void> updateAssignmentStatus(String id, String status) async {
    assignments = assignments
        .map((a) => a.id == id ? a.copyWith(status: status) : a)
        .toList();
    _safeNotify();
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.assignmentStatus(id),
        data: {'status': status},
      );
    } catch (_) {
      await fetchAll();
    }
  }

  // --- PRACTICALS ---
  Future<String?> createPractical({
    required String title,
    required String subject,
    String labName = 'Lab 1',
    String faculty = 'Faculty In-Charge',
    String dueInDaysText = 'Due this week',
    String? dueDateStr,
    String? attachmentName,
    String? attachmentUrl,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.practicals,
        data: {
          'title': title.trim(),
          'subject': subject.trim(),
          'labName': labName.trim(),
          'faculty': faculty.trim(),
          'dueInDaysText': dueInDaysText.trim(),
          if (dueDateStr != null && dueDateStr.trim().isNotEmpty)
            'dueDateStr': dueDateStr.trim(),
          if (attachmentName != null && attachmentName.trim().isNotEmpty)
            'attachmentName': attachmentName.trim(),
          if (attachmentUrl != null && attachmentUrl.trim().isNotEmpty)
            'attachmentUrl': attachmentUrl.trim(),
          'tags': ['Lab Manual'],
        },
      );
      if (res.data is Map<String, dynamic>) {
        practicals = [
          PracticalModel.fromJson(res.data as Map<String, dynamic>),
          ...practicals,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not save practical.';
    } catch (e) {
      return _extractDioError(e, 'Failed to add lab practical.');
    }
  }

  Future<void> togglePracticalComplete(String id, bool completed) async {
    practicals = practicals
        .map((p) => p.id == id ? p.copyWith(completed: completed) : p)
        .toList();
    _safeNotify();
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.practicalComplete(id),
        data: {'completed': completed},
      );
    } catch (_) {
      await fetchAll();
    }
  }

  // --- EXAMS ---
  Future<String?> createExam({
    required String title,
    required String subject,
    required String dateStr,
    String type = 'Mid-Sem',
    String timeStr = '10:00 AM',
    String room = 'Main Hall',
    String syllabus = '',
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.exams,
        data: {
          'title': title.trim(),
          'subject': subject.trim(),
          'type': type,
          'dateStr': dateStr.trim(),
          'timeStr': timeStr.trim(),
          'room': room.trim(),
          'syllabus': syllabus.trim(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        exams = [
          ExamModel.fromJson(res.data as Map<String, dynamic>),
          ...exams,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not schedule exam.';
    } catch (e) {
      return _extractDioError(e, 'Failed to schedule exam.');
    }
  }

  // --- NOTES & FORUM QUESTIONS ---
  Future<String?> createNote({
    required String title,
    required String subject,
    required String fileUrl,
    String category = 'Notes',
    String? fileSize,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.notes,
        data: {
          'title': title.trim(),
          'subject': subject.trim(),
          'branch': selectedBranch,
          'semester': selectedSemester,
          'fileUrl': fileUrl.trim(),
          'category': category.trim(),
          if (fileSize != null && fileSize.trim().isNotEmpty)
            'fileSize': fileSize.trim(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        notes = [
          DriveNoteModel.fromJson(res.data as Map<String, dynamic>),
          ...notes,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not upload note link.';
    } catch (e) {
      return _extractDioError(e, 'Failed to share note URL.');
    }
  }

  Future<void> recordNoteDownload(String id) async {
    notes = notes
        .map((n) => n.id == id ? n.copyWith(downloads: n.downloads + 1) : n)
        .toList();
    _safeNotify();
    try {
      await dio.post<dynamic>(ApiEndpoints.noteDownload(id));
    } catch (_) {}
  }

  Future<String?> createQuestion({
    required String title,
    required String subject,
    required String description,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.questions,
        data: {
          'title': title.trim(),
          'subject': subject.trim(),
          'description': description.trim(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        questions = [
          QuestionForumModel.fromJson(res.data as Map<String, dynamic>),
          ...questions,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not post question.';
    } catch (e) {
      return _extractDioError(e, 'Failed to post forum question.');
    }
  }

  // --- PERSONAL STUDENT TASKS ---
  Future<String?> createTask({
    required String title,
    String category = 'Academic',
    String priority = 'NORMAL',
    String? dueDate,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.tasks,
        data: {
          'title': title.trim(),
          'category': category,
          'priority': priority,
          if (dueDate != null && dueDate.trim().isNotEmpty)
            'dueDate': dueDate.trim(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        tasks = [
          AcademicTaskModel.fromJson(res.data as Map<String, dynamic>),
          ...tasks,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not create task.';
    } catch (e) {
      return _extractDioError(e, 'Failed to create task.');
    }
  }

  Future<void> toggleTask(String id, bool completed) async {
    tasks = tasks
        .map((t) => t.id == id ? t.copyWith(isCompleted: completed) : t)
        .toList();
    _safeNotify();
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.taskById(id),
        data: {'isCompleted': completed},
      );
    } catch (_) {
      await fetchAll();
    }
  }

  Future<void> deleteTask(String id) async {
    tasks = tasks.where((t) => t.id != id).toList();
    _safeNotify();
    try {
      await dio.delete<void>(ApiEndpoints.taskById(id));
    } catch (_) {
      await fetchAll();
    }
  }

  // --- CAMPUS EVENTS ---
  Future<String?> createEvent({
    required String title,
    required String description,
    required String dateTimeStr,
    required String venue,
    String category = 'Club',
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.events,
        data: {
          'title': title.trim(),
          'category': category,
          'description': description.trim(),
          'dateTimeStr': dateTimeStr.trim(),
          'venue': venue.trim(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        events = [
          CampusEventModel.fromJson(res.data as Map<String, dynamic>),
          ...events,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not create event.';
    } catch (e) {
      return _extractDioError(e, 'Failed to publish event.');
    }
  }

  Future<void> toggleEventRsvp(CampusEventModel evt) async {
    final nextInterested = !evt.isInterested;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.eventInterest(evt.id),
        data: {'interested': nextInterested},
      );
      if (res.data is Map<String, dynamic>) {
        final updated =
            CampusEventModel.fromJson(res.data as Map<String, dynamic>);
        events = events.map((e) => e.id == evt.id ? updated : e).toList();
        _safeNotify();
      }
    } catch (_) {
      await fetchAll();
    }
  }

  // --- FACULTY, LOST & FOUND, COMPLAINTS ---
  Future<String?> addFaculty({
    required String name,
    required String department,
    String cabin = '',
    String officeHours = '',
    String email = '',
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.faculty,
        data: {
          'name': name.trim(),
          'department': department.trim(),
          'cabin': cabin.trim(),
          'officeHours': officeHours.trim(),
          'email': email.trim(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        facultyList = [
          FacultyModel.fromJson(res.data as Map<String, dynamic>),
          ...facultyList,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not save faculty profile.';
    } catch (e) {
      return _extractDioError(e, 'Failed to add faculty.');
    }
  }

  Future<String?> createLostFound({
    required String title,
    required String location,
    String status = 'Found',
    String category = 'Other',
    String? description,
    String? photoUrl,
    String? reporterName,
    String? reporterContact,
    String? reporterDetails,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.lostFound,
        data: {
          'title': title.trim(),
          'location': location.trim(),
          'status': status,
          'category': category,
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          if (photoUrl != null && photoUrl.trim().isNotEmpty)
            'photoUrl': photoUrl.trim(),
          if (reporterName != null && reporterName.trim().isNotEmpty)
            'reporterName': reporterName.trim(),
          if (reporterContact != null && reporterContact.trim().isNotEmpty)
            'reporterContact': reporterContact.trim(),
          if (reporterDetails != null && reporterDetails.trim().isNotEmpty)
            'reporterDetails': reporterDetails.trim(),
        },
      );
      if (res.data is Map<String, dynamic>) {
        lostItems = [
          LostFoundModel.fromJson(res.data as Map<String, dynamic>),
          ...lostItems,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not report item.';
    } catch (e) {
      return _extractDioError(e, 'Failed to post lost/found item.');
    }
  }

  Future<void> markLostFoundClaimed(String id, {String status = 'Claimed'}) async {
    lostItems = lostItems
        .map((i) => i.id == id ? i.copyWith(status: status) : i)
        .toList();
    _safeNotify();
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.lostFoundStatus(id),
        data: {'status': status},
      );
    } catch (_) {
      await fetchAll();
    }
  }

  Future<String?> createComplaint({
    required String title,
    required String description,
    String category = 'Hostel',
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.complaints,
        data: {
          'title': title.trim(),
          'description': description.trim(),
          'category': category,
        },
      );
      if (res.data is Map<String, dynamic>) {
        complaints = [
          ComplaintModel.fromJson(res.data as Map<String, dynamic>),
          ...complaints,
        ];
        _safeNotify();
        return null;
      }
      return 'Could not submit ticket.';
    } catch (e) {
      return _extractDioError(e, 'Failed to submit complaint.');
    }
  }

  Future<void> updateComplaintStatus(String id, String status) async {
    complaints = complaints
        .map((c) => c.id == id ? c.copyWith(status: status) : c)
        .toList();
    _safeNotify();
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.complaintStatus(id),
        data: {'status': status},
      );
    } catch (_) {
      await fetchAll();
    }
  }

  Future<String?> addTimetableSlot({
    required String dayName,
    required String subjectName,
    required String startTime,
    required String endTime,
    String type = 'Theory',
    String room = '',
    String faculty = '',
  }) async {
    final slot = TimetableSlotModel(
      id: 'slot-${DateTime.now().millisecondsSinceEpoch}',
      subjectName: subjectName.trim(),
      type: type,
      startTime: startTime.trim(),
      endTime: endTime.trim(),
      room: room.trim().isEmpty ? roomNo : room.trim(),
      faculty: faculty.trim().isEmpty ? 'Faculty' : faculty.trim(),
    );

    final updatedDays = List<TimetableDayModel>.from(timetable);
    final idx = updatedDays.indexWhere(
      (d) => d.day.toLowerCase() == dayName.toLowerCase(),
    );
    if (idx >= 0) {
      final existing = updatedDays[idx];
      updatedDays[idx] = TimetableDayModel(
        day: existing.day,
        dateStr: existing.dateStr,
        isToday: existing.isToday,
        slots: [...existing.slots, slot],
      );
    } else {
      updatedDays.add(
        TimetableDayModel(day: dayName, slots: [slot]),
      );
    }

    try {
      await dio.post<dynamic>(
        ApiEndpoints.timetable,
        data: {
          'branch': selectedBranch,
          'semester': selectedSemester,
          if (selectedBatch != 'All') 'batch': selectedBatch,
          'roomNo': roomNo,
          'schedule': updatedDays
              .map((d) => {
                    'day': d.day,
                    'dateStr': d.dateStr,
                    'isToday': d.isToday,
                    'slots': d.slots
                        .map((s) => {
                              'id': s.id,
                              'subjectName': s.subjectName,
                              'code': s.code,
                              'type': s.type,
                              'startTime': s.startTime,
                              'endTime': s.endTime,
                              'room': s.room,
                              'faculty': s.faculty,
                            })
                        .toList(),
                  })
              .toList(),
        },
      );
      timetable = updatedDays;
      _safeNotify();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not save timetable slot.');
    }
  }

  /// Extracts a timetable PDF/PNG via Gemini AI Vision OCR and persists both
  /// the weekly Timetable and SubjectCatalog in PostgreSQL so Web, Mobile, and Desktop sync together.
  Future<String?> importAndDeployTimetableDocument({
    required String fileBase64,
    required String mimeType,
    required String branch,
    required int semester,
    String batch = 'All',
  }) async {
    try {
      final parseRes = await dio.post<dynamic>(
        '${ApiEndpoints.timetable}/parse-document',
        options: Options(receiveTimeout: const Duration(seconds: 35)),
        data: {
          'fileBase64': fileBase64,
          'mimeType': mimeType,
          'branch': branch,
          'semester': semester,
          'batch': batch,
        },
      );
      final raw = parseRes.data;
      if (raw is! Map<String, dynamic> || raw['success'] != true) {
        final serverErr = raw is Map<String, dynamic>
            ? (raw['error'] ?? raw['message'])?.toString()
            : null;
        return serverErr?.isNotEmpty == true
            ? serverErr
            : 'Could not extract timetable structure from this file.';
      }
      final payload =
          raw['data'] is Map<String, dynamic> ? raw['data'] as Map<String, dynamic> : raw;
      final schedule = payload['timetable'];
      if (schedule is! List || schedule.isEmpty) {
        return 'No schedule periods were found in the uploaded document.';
      }
      final subjects = payload['subjects'] is List ? payload['subjects'] as List : const [];
      final resolvedRoom = payload['roomNo']?.toString() ?? roomNo;
      final resolvedDate = payload['effectiveDate']?.toString() ?? '';

      await dio.post<dynamic>(
        ApiEndpoints.timetable,
        data: {
          'branch': branch,
          'semester': semester,
          if (batch != 'All') 'batch': batch,
          'schedule': schedule,
          if (subjects.isNotEmpty) 'subjects': subjects,
          if (resolvedRoom.isNotEmpty) 'roomNo': resolvedRoom,
          if (resolvedDate.isNotEmpty) 'effectiveDate': resolvedDate,
        },
      );

      selectedBranch = branch;
      selectedSemester = semester;
      selectedBatch = batch;
      await fetchAll();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Failed to parse or deploy timetable PDF.');
    }
  }

  // --- GOOGLE GMAIL & DRIVE OAUTH (INSTITUTIONAL DOMAIN LOCKED) ---
  Future<String?> getGmailConnectUrl({String returnTo = 'mobile'}) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.gmailConnectUrl,
        queryParameters: {'returnTo': returnTo},
      );
      if (res.data is Map<String, dynamic>) {
        return res.data['url'] as String?;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> disconnectGmail() async {
    try {
      await dio.delete<void>(ApiEndpoints.gmailDisconnect);
      gmailConnected = false;
      gmailEmail = null;
      _safeNotify();
    } catch (_) {}
  }

  Future<void> fetchDriveStatus() async {
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.driveStatus);
      if (res.data is Map<String, dynamic>) {
        final d = res.data as Map<String, dynamic>;
        driveConnected = d['connected'] as bool? ?? false;
        driveEmail = d['email'] as String?;
        if (d['expectedDomains'] is List && expectedDomains.isEmpty) {
          expectedDomains = (d['expectedDomains'] as List)
              .map((e) => e.toString())
              .toList();
        }
        _safeNotify();
      }
    } catch (_) {}
  }

  Future<String?> getDriveConnectUrl({String returnTo = 'mobile'}) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.driveConnectUrl,
        queryParameters: {'returnTo': returnTo},
      );
      if (res.data is Map<String, dynamic>) {
        return res.data['url'] as String?;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> disconnectDrive() async {
    try {
      await dio.delete<void>(ApiEndpoints.driveDisconnect);
      driveConnected = false;
      driveEmail = null;
      _safeNotify();
    } catch (_) {}
  }

  Future<String> runDriveSync() async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.driveSyncRun,
        data: {'branch': selectedBranch, 'semester': selectedSemester},
      );
      final data = res.data;
      if (data is Map<String, dynamic> && data['success'] == true) {
        final count = (data['syncedCount'] as num?)?.toInt() ?? 0;
        await fetchAll();
        return 'Synced $count document(s) from institutional Google Drive.';
      }
      return (data is Map ? data['message']?.toString() : null) ??
          'Connect your institutional Google Drive first.';
    } catch (e) {
      return _extractDioError(e, 'Drive sync failed.');
    }
  }

  // --- SUBJECTS CATALOG CRUD ---
  Future<void> fetchSubjectsCatalog() async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.subjects,
        queryParameters: {'branch': selectedBranch, 'semester': selectedSemester},
      );
      if (res.data != null) {
        subjectsCatalog = _parseList(res.data, SubjectCatalogModel.fromJson);
        _safeNotify();
      }
    } catch (_) {}
  }

  Future<String?> createSubject({
    required String code,
    required String name,
    String faculty = '',
    String room = '',
    int credits = 4,
    int weeklyHours = 4,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.subjects,
        data: {
          'code': code.trim(),
          'name': name.trim(),
          'branch': selectedBranch,
          'semester': selectedSemester,
          'faculty': faculty.trim(),
          'room': room.trim(),
          'credits': credits,
          'weeklyHours': weeklyHours,
        },
      );
      await fetchSubjectsCatalog();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not add subject.');
    }
  }

  Future<void> deleteSubject(String id) async {
    try {
      await dio.delete<void>(ApiEndpoints.subjectById(id));
      subjectsCatalog = subjectsCatalog.where((s) => s.id != id).toList();
      _safeNotify();
    } catch (_) {}
  }

  // --- WHATSAPP SELECTIVE GROUP SYNC ---
  Future<Map<String, dynamic>?> parseAndSyncWhatsApp({
    required String rawText,
    List<String>? selectedGroups,
    bool previewOnly = false,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.whatsappParseAndSync,
        data: {
          'rawText': rawText,
          if (selectedGroups != null) 'selectedGroups': selectedGroups,
          'previewOnly': previewOnly,
        },
      );
      if (!previewOnly) {
        await fetchAll();
      }
      return res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : null;
    } catch (_) {
      return null;
    }
  }

  // --- ASSETS UPLOAD & 10-SECTION STUDENT PROFILE ---
  Future<Map<String, dynamic>?> uploadUniversityAsset({
    required String kind,
    required String fileName,
    required String mimeType,
    required String base64Data,
  }) async {
    lastUploadError = null;
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.universityAssetsUpload,
        options: Options(receiveTimeout: const Duration(seconds: 45)),
        data: {
          'kind': kind,
          'fileName': fileName,
          'mimeType': mimeType,
          'base64Data': base64Data,
        },
      );
      return res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : null;
    } catch (e) {
      lastUploadError = _extractDioError(e, 'Failed to upload asset.');
      return null;
    }
  }

  Future<StudentProfileFullModel?> fetchMyStudentProfile() async {
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.studentProfileMe);
      if (res.data is Map<String, dynamic>) {
        studentProfile =
            StudentProfileFullModel.fromJson(res.data as Map<String, dynamic>);
        _safeNotify();
        return studentProfile;
      }
    } catch (_) {}
    return null;
  }

  Future<String?> updateMyStudentProfile(Map<String, dynamic> payload) async {
    try {
      final res = await dio.patch<dynamic>(
        ApiEndpoints.studentProfileMe,
        data: payload,
      );
      if (res.data is Map<String, dynamic>) {
        studentProfile =
            StudentProfileFullModel.fromJson(res.data as Map<String, dynamic>);
        _safeNotify();
      }
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not save student profile.');
    }
  }

  Future<String?> submitStudentVerification({
    String? idCardFrontUrl,
    String? idCardBackUrl,
    String? enrollmentNumber,
    String? fullName,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.studentProfileVerificationSubmit,
        options: Options(receiveTimeout: const Duration(seconds: 25)),
        data: {
          if (idCardFrontUrl != null) 'idCardFrontUrl': idCardFrontUrl,
          if (idCardBackUrl != null) 'idCardBackUrl': idCardBackUrl,
          if (enrollmentNumber != null) 'enrollmentNumber': enrollmentNumber,
          if (fullName != null) 'fullName': fullName,
        },
      );
      if (res.data is Map<String, dynamic>) {
        studentProfile =
            StudentProfileFullModel.fromJson(res.data as Map<String, dynamic>);
        _safeNotify();
      }
      await fetchMyStudentProfile();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Verification submission failed.');
    }
  }

  Future<String> buildAuthorizedFileUrl(
    String rawUrl, {
    bool forceDownload = false,
  }) async {
    var trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('/api/')) {
      trimmed = '${ApiEndpoints.socketUrl}$trimmed';
    } else if (trimmed.startsWith('/')) {
      trimmed = '${ApiEndpoints.baseUrl}$trimmed';
    }

    final lower = trimmed.toLowerCase();
    final isCloudinary = lower.contains('res.cloudinary.com/') || lower.contains('cloudinary.com/');
    final isDriveOrCloud = lower.contains('drive.google.com') ||
        lower.contains('docs.google.com') ||
        lower.contains('storage.googleapis.com');
    final isPdfOrRaw = lower.contains('.pdf') || lower.contains('/raw/upload/');

    if ((isCloudinary && (isPdfOrRaw || forceDownload)) || (forceDownload && isDriveOrCloud)) {
      final dlFlag = forceDownload ? '&download=1' : '';
      trimmed =
          '${ApiEndpoints.socketUrl}/api/chat/proxy-file?url=${Uri.encodeQueryComponent(trimmed)}$dlFlag';
    }

    if (trimmed.contains('/api/chat/files/') ||
        trimmed.contains('/api/chat/proxy-file') ||
        trimmed.contains('/api/universities/drive/files/') ||
        trimmed.contains('/api/university/drive/files/')) {
      try {
        final token = await SecureStorageService(
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
          ),
        ).getAccessToken();
        if (token != null && token.trim().isNotEmpty) {
          final sep = trimmed.contains('?') ? '&' : '?';
          return '$trimmed${sep}token=${Uri.encodeQueryComponent(token.trim())}';
        }
      } catch (_) {}
    }
    return trimmed;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}
