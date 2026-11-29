import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../models/academics_models.dart';

final academicsServiceProvider = ChangeNotifierProvider<AcademicsService>((ref) {
  final service = AcademicsService(dio: ref.watch(apiClientProvider));
  ref.onDispose(service.dispose);
  return service;
});

class AcademicsService extends ChangeNotifier {
  final Dio dio;
  bool _disposed = false;

  String selectedBranch = 'CSE';
  int selectedSemester = 1;
  String roomNo = 'Room 138';

  List<TimetableDayModel> timetable = const [];
  List<AttendanceSubjectModel> attendance = const [];
  List<CampusNoticeModel> notices = const [];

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

  Future<void> fetchAll() async {
    isLoading = true;
    errorMessage = null;
    _safeNotify();

    try {
      final responses = await Future.wait([
        dio.get<dynamic>(
          ApiEndpoints.timetable,
          queryParameters: {
            'branch': selectedBranch,
            'semester': selectedSemester,
          },
        ),
        dio.get<dynamic>(ApiEndpoints.attendance),
        dio.get<dynamic>(ApiEndpoints.notices),
      ]);

      final ttData = responses[0].data;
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

      final attData = responses[1].data;
      if (attData is List) {
        attendance = attData
            .whereType<Map<String, dynamic>>()
            .map(AttendanceSubjectModel.fromJson)
            .toList();
      } else if (attData is Map<String, dynamic> && attData['data'] is List) {
        attendance = (attData['data'] as List)
            .whereType<Map<String, dynamic>>()
            .map(AttendanceSubjectModel.fromJson)
            .toList();
      }

      final noticeData = responses[2].data;
      if (noticeData is List) {
        notices = noticeData
            .whereType<Map<String, dynamic>>()
            .map(CampusNoticeModel.fromJson)
            .toList();
      } else if (noticeData is Map<String, dynamic> &&
          noticeData['data'] is List) {
        notices = (noticeData['data'] as List)
            .whereType<Map<String, dynamic>>()
            .map(CampusNoticeModel.fromJson)
            .toList();
      }
    } catch (_) {
      errorMessage = 'Could not sync live academic data. Pull down to retry.';
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  Future<void> updateMatrix({String? branch, int? semester}) async {
    if (branch != null) selectedBranch = branch;
    if (semester != null) selectedSemester = semester;
    await fetchAll();
  }

  Future<void> logClassAttendance(String subjectName, bool attended) async {
    // Optimistic update while syncing to backend API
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
    _safeNotify();

    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.logAttendance,
        data: {
          'subjectName': subjectName,
          'attended': attended,
        },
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
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not post campus notice.';
    } catch (_) {
      return 'Could not post campus notice.';
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
