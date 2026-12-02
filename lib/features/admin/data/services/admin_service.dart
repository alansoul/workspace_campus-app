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

  Map<String, dynamic> marketplaceMetrics = const {};
  List<Map<String, dynamic>> pendingKycProfiles = const [];
  List<Map<String, dynamic>> pendingProviderAccounts = const [];
  List<Map<String, dynamic>> adminDisputes = const [];
  List<Map<String, dynamic>> auditLogs = const [];
  List<Map<String, dynamic>> reconciliations = const [];
  List<Map<String, dynamic>> recentJobs = const [];
  List<Map<String, dynamic>> recentReviews = const [];

  bool isLoading = false;
  bool isLoadingGovernance = false;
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
      await fetchMarketplaceGovernance();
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

  Future<void> fetchMarketplaceGovernance() async {
    isLoadingGovernance = true;
    _safeNotify();
    try {
      Response<dynamic> emptyResp() =>
          Response<dynamic>(requestOptions: RequestOptions());
      final res = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.adminMarketplaceOverview).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminMarketplaceDisputes).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminMarketplaceAuditLogs).catchError((_) => emptyResp()),
      ]);
      final ov = res[0].data;
      if (ov is Map<String, dynamic>) {
        marketplaceMetrics =
            (ov['metrics'] as Map<String, dynamic>?) ?? const {};
        pendingKycProfiles = (ov['pendingKycProfiles'] is List)
            ? (ov['pendingKycProfiles'] as List)
                .whereType<Map<String, dynamic>>()
                .toList()
            : const [];
        pendingProviderAccounts = (ov['pendingProviderAccounts'] is List)
            ? (ov['pendingProviderAccounts'] as List)
                .whereType<Map<String, dynamic>>()
                .toList()
            : const [];
        reconciliations = (ov['reconciliations'] is List)
            ? (ov['reconciliations'] as List)
                .whereType<Map<String, dynamic>>()
                .toList()
            : const [];
        recentJobs = (ov['recentJobs'] is List)
            ? (ov['recentJobs'] as List)
                .whereType<Map<String, dynamic>>()
                .toList()
            : const [];
        recentReviews = (ov['recentReviews'] is List)
            ? (ov['recentReviews'] as List)
                .whereType<Map<String, dynamic>>()
                .toList()
            : const [];
      }
      final disp = res[1].data;
      if (disp is List) {
        adminDisputes = disp.whereType<Map<String, dynamic>>().toList();
      }
      final logs = res[2].data;
      if (logs is List) {
        auditLogs = logs.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {
    } finally {
      isLoadingGovernance = false;
      _safeNotify();
    }
  }

  Future<String?> reviewKyc({
    required String targetType,
    required String targetId,
    required String status,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminMarketplaceKycReview,
        data: {
          'targetType': targetType,
          'targetId': targetId,
          'status': status,
        },
      );
      await fetchMarketplaceGovernance();
      return null;
    } catch (_) {
      return 'Could not review KYC verification.';
    }
  }

  Future<String?> resolveDispute({
    required String disputeId,
    required String decision,
    required String notes,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminResolveDispute(disputeId),
        data: {'decision': decision, 'resolutionNotes': notes.trim()},
      );
      await fetchMarketplaceGovernance();
      return null;
    } catch (_) {
      return 'Could not resolve dispute.';
    }
  }

  Future<String?> reconcileSettlement({
    required String provider,
    required String settlementDateIso,
    required int providerTotalMinor,
    String? notes,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminMarketplaceReconcile,
        data: {
          'provider': provider,
          'settlementDate': settlementDateIso,
          'currency': 'INR',
          'providerTotalMinor': providerTotalMinor,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
      await fetchMarketplaceGovernance();
      return null;
    } catch (_) {
      return 'Could not record settlement reconciliation.';
    }
  }

  Future<String?> moderateEntity({
    required String entityType,
    required String entityId,
    required bool currentlyModerated,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminMarketplaceModerate,
        data: {
          'entityType': entityType,
          'entityId': entityId,
          'action': currentlyModerated ? 'RESTORE' : 'MODERATE',
        },
      );
      await fetchMarketplaceGovernance();
      return null;
    } catch (_) {
      return 'Moderation update failed.';
    }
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
