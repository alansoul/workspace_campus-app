import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';

class AdminUserRow {
  const AdminUserRow({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.status,
    this.branch,
    this.semester,
  });

  final String id;
  final String fullName;
  final String email;
  final String role;
  final String status;
  final String? branch;
  final int? semester;

  factory AdminUserRow.fromJson(Map<String, dynamic> json) => AdminUserRow(
        id: (json['id'] as String?) ?? '',
        fullName: (json['fullName'] as String?) ?? 'Member',
        email: (json['email'] as String?) ?? '',
        role: (json['role'] as String?) ?? 'STUDENT',
        status: (json['status'] as String?) ?? 'ACTIVE',
        branch: json['branch'] as String?,
        semester: (json['semester'] as num?)?.toInt(),
      );
}

final adminServiceProvider = ChangeNotifierProvider<AdminService>((ref) {
  return AdminService(dio: ref.watch(apiClientProvider));
});

class AdminService extends ChangeNotifier {
  final Dio dio;
  bool _disposed = false;

  String universityName = 'University Workspace';
  List<String> domains = const [];
  int totalStudents = 0;
  int totalNotes = 0;
  int totalGigs = 0;
  int totalNotices = 0;
  int totalEvents = 0;
  int pendingComplaints = 0;
  List<AdminUserRow> users = const [];

  bool isLoading = false;
  String? errorMessage;

  AdminService({required this.dio, bool autoInit = true}) {
    if (autoInit && !_isWidgetTestEnvironment()) {
      fetchOverview();
    }
  }

  static bool _isWidgetTestEnvironment() {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return true;
    }
  }

  Future<void> fetchOverview() async {
    isLoading = true;
    errorMessage = null;
    _safeNotify();

    try {
      final results = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.adminOverview),
        dio.get<dynamic>(ApiEndpoints.adminUsers),
      ]);

      final ov = results[0].data;
      if (ov is Map<String, dynamic>) {
        final uni = ov['university'];
        if (uni is Map<String, dynamic>) {
          universityName = (uni['name'] as String?) ?? universityName;
          final rawDomains = uni['domains'];
          if (rawDomains is List) {
            domains = rawDomains
                .whereType<Map<String, dynamic>>()
                .map((d) => (d['domain'] as String?) ?? '')
                .where((d) => d.isNotEmpty)
                .toList();
          }
        }
        final metrics = ov['metrics'];
        if (metrics is Map<String, dynamic>) {
          totalStudents = (metrics['totalStudents'] as num?)?.toInt() ?? 0;
          totalNotes = (metrics['totalNotes'] as num?)?.toInt() ?? 0;
          totalGigs = (metrics['totalGigs'] as num?)?.toInt() ?? 0;
          totalNotices = (metrics['totalNotices'] as num?)?.toInt() ?? 0;
          totalEvents = (metrics['totalEvents'] as num?)?.toInt() ?? 0;
          pendingComplaints =
              (metrics['pendingComplaints'] as num?)?.toInt() ?? 0;
        }
      }

      final uData = results[1].data;
      if (uData is List) {
        users = uData
            .whereType<Map<String, dynamic>>()
            .map(AdminUserRow.fromJson)
            .toList();
      }
    } catch (_) {
      errorMessage = 'Could not load admin telemetry.';
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  Future<void> toggleUserStatus(AdminUserRow user) async {
    final nextStatus = user.status == 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE';
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.adminUserStatus(user.id),
        data: {'status': nextStatus},
      );
      users = users
          .map((u) => u.id == user.id
              ? AdminUserRow(
                  id: u.id,
                  fullName: u.fullName,
                  email: u.email,
                  role: u.role,
                  status: nextStatus,
                  branch: u.branch,
                  semester: u.semester,
                )
              : u)
          .toList();
      _safeNotify();
    } catch (_) {}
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
