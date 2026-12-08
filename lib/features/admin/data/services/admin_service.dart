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

  // Northstar Control Centre (/admin/control/* & extended /admin/marketplace/*)
  Map<String, dynamic> controlOverview = const {};
  Map<String, dynamic> controlMetrics = const {};
  Map<String, dynamic> controlFinancial = const {};
  Map<String, dynamic> controlPendingActions = const {};
  List<Map<String, dynamic>> controlActivity = const [];
  Map<String, dynamic> systemHealth = const {};

  List<Map<String, dynamic>> controlUsers = const [];
  int controlUsersTotal = 0;
  Map<String, dynamic>? selectedUserDetail;
  List<Map<String, dynamic>> agencies = const [];
  List<Map<String, dynamic>> universities = const [];

  List<Map<String, dynamic>> adminJobs = const [];
  List<Map<String, dynamic>> adminServices = const [];
  List<Map<String, dynamic>> adminReviews = const [];
  List<Map<String, dynamic>> adminPortfolios = const [];
  List<Map<String, dynamic>> adminCategories = const [];
  List<Map<String, dynamic>> adminContracts = const [];
  Map<String, dynamic>? selectedContractDetail;
  List<Map<String, dynamic>> supportTickets = const [];
  List<Map<String, dynamic>> contentReports = const [];

  List<Map<String, dynamic>> adminPayments = const [];
  List<Map<String, dynamic>> adminPayouts = const [];
  List<Map<String, dynamic>> adminRefunds = const [];
  List<Map<String, dynamic>> adminWebhooks = const [];
  List<Map<String, dynamic>> adminInvoices = const [];
  Map<String, dynamic> securityOverview = const {};
  List<Map<String, dynamic>> filteredAuditLogs = const [];
  List<Map<String, dynamic>> platformSettings = const [];

  bool isLoading = false;
  bool isLoadingGovernance = false;
  bool isLoadingControl = false;
  String? errorMessage;

  static const Set<String> adminRoles = {
    'ADMIN',
    'CAMPUS_ADMIN',
    'SUPER_ADMIN',
    'FINANCE_OPERATOR',
    'SUPPORT_OPERATOR',
  };

  static bool hasAdminRole(String? role, {bool isAdminCapable = false}) =>
      isAdminCapable || (role != null && adminRoles.contains(role));

  static bool canAdjudicateFinance(String? role) =>
      role == 'ADMIN' || role == 'SUPER_ADMIN' || role == 'FINANCE_OPERATOR';

  static bool canManageStaff(String? role) =>
      role == 'ADMIN' || role == 'SUPER_ADMIN';

  static bool isCampusScoped(String? role) => role == 'CAMPUS_ADMIN';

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

  List<Map<String, dynamic>> _extractMapList(dynamic raw, [List<String> keys = const ['items', 'data', 'logs', 'results']]) {
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    if (raw is Map<String, dynamic>) {
      for (final key in keys) {
        final v = raw[key];
        if (v is List) {
          return v.whereType<Map<String, dynamic>>().toList();
        }
      }
    }
    return const [];
  }

  String _extractDioError(Object e, String fallback) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map<String, dynamic>) {
        final msg = data['message'];
        if (msg is String && msg.trim().isNotEmpty) return msg;
        if (msg is List && msg.isNotEmpty) return msg.join(', ');
      }
    }
    return fallback;
  }

  Future<void> fetchControlOverview() async {
    isLoadingControl = true;
    _safeNotify();
    try {
      Response<dynamic> emptyResp() =>
          Response<dynamic>(requestOptions: RequestOptions());
      final res = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.adminControlOverview).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminControlSystemHealth).catchError((_) => emptyResp()),
      ]);
      final ov = res[0].data;
      if (ov is Map<String, dynamic>) {
        controlOverview = ov;
        controlMetrics = (ov['metrics'] as Map<String, dynamic>?) ?? const {};
        controlFinancial = (ov['financial'] as Map<String, dynamic>?) ?? const {};
        controlPendingActions =
            (ov['pendingActions'] as Map<String, dynamic>?) ?? const {};
        controlActivity = _extractMapList(ov['recentActivity'] ?? ov['activity']);
      }
      final health = res[1].data;
      if (health is Map<String, dynamic>) {
        systemHealth = health;
      }
    } catch (_) {
    } finally {
      isLoadingControl = false;
      _safeNotify();
    }
  }

  Future<void> fetchSystemHealth() async {
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.adminControlSystemHealth);
      if (res.data is Map<String, dynamic>) {
        systemHealth = res.data as Map<String, dynamic>;
        _safeNotify();
      }
    } catch (_) {}
  }

  Future<void> fetchControlUsers({
    String? search,
    String? status,
    String? segment,
    String? role,
    bool? verified,
    int page = 1,
    int limit = 25,
  }) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.adminControlUsers,
        queryParameters: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (status != null && status.isNotEmpty && status != 'ALL') 'status': status,
          if (segment != null && segment.isNotEmpty && segment != 'ALL') 'segment': segment,
          if (role != null && role.isNotEmpty && role != 'ALL') 'role': role,
          'verified': ?verified,
          'page': page,
          'limit': limit,
        },
      );
      final data = res.data;
      controlUsers = _extractMapList(data, const ['users', 'items', 'data']);
      if (data is Map<String, dynamic>) {
        controlUsersTotal = (data['total'] as num?)?.toInt() ?? controlUsers.length;
      } else {
        controlUsersTotal = controlUsers.length;
      }
      _safeNotify();
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> fetchUserDetail(String id) async {
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.adminControlUserDetail(id));
      if (res.data is Map<String, dynamic>) {
        selectedUserDetail = res.data as Map<String, dynamic>;
        _safeNotify();
        return selectedUserDetail;
      }
    } catch (_) {}
    return null;
  }

  Future<String?> updateUserGovernance(
    String id, {
    String? status,
    bool? isMarketplaceRestricted,
    bool? isMessagingRestricted,
    bool? isWithdrawalFrozen,
    String? adminNotes,
    required String reason,
  }) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.adminControlUserGovernance(id),
        data: {
          'status': ?status,
          'isMarketplaceRestricted': ?isMarketplaceRestricted,
          'isMessagingRestricted': ?isMessagingRestricted,
          'isWithdrawalFrozen': ?isWithdrawalFrozen,
          'adminNotes': ?adminNotes,
          'reason': reason.trim(),
        },
      );
      await Future.wait([fetchControlUsers(), fetchUserDetail(id)]);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update user governance.');
    }
  }

  Future<String?> verifyStudent(
    String id, {
    required bool verified,
    String? reason,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminControlUserVerifyStudent(id),
        data: {
          'verified': verified,
          if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        },
      );
      await Future.wait([fetchControlUsers(), fetchUserDetail(id)]);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update student verification.');
    }
  }

  Future<String?> revokeUserSessions(String id, {String? sessionId}) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminControlUserRevokeSessions(id),
        data: {'sessionId': ?sessionId},
      );
      await fetchUserDetail(id);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not revoke user sessions.');
    }
  }

  Future<String?> assignStaffRole(
    String id, {
    required String role,
    String? universityId,
    required String reason,
  }) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.adminControlUserRole(id),
        data: {
          'role': role,
          'universityId': ?universityId,
          'reason': reason.trim(),
        },
      );
      await Future.wait([fetchControlUsers(), fetchUserDetail(id)]);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not assign staff role.');
    }
  }

  Future<void> fetchAgencies({String? search}) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.adminControlAgencies,
        queryParameters: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      agencies = _extractMapList(res.data, const ['agencies', 'items', 'data']);
      _safeNotify();
    } catch (_) {}
  }

  Future<String?> verifyAgency(String id, {required bool verified}) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminControlVerifyAgency(id),
        data: {'verified': verified},
      );
      await fetchAgencies();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update agency verification.');
    }
  }

  Future<void> fetchUniversities() async {
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.adminControlUniversities);
      universities = _extractMapList(res.data, const ['universities', 'items', 'data']);
      _safeNotify();
    } catch (_) {}
  }

  Future<String?> updateUniversityStatus(
    String id, {
    required String status,
    required String reason,
  }) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.adminControlUniversityStatus(id),
        data: {'status': status, 'reason': reason.trim()},
      );
      await fetchUniversities();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update university status.');
    }
  }

  Future<String?> addUniversityDomain(
    String id, {
    required String domain,
    bool isVerified = false,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminControlUniversityDomains(id),
        data: {'domain': domain.trim(), 'isVerified': isVerified},
      );
      await fetchUniversities();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not add domain.');
    }
  }

  Future<void> fetchMarketplaceCatalogAdmin({String? search, String? status}) async {
    try {
      Response<dynamic> emptyResp() =>
          Response<dynamic>(requestOptions: RequestOptions());
      final qp = {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (status != null && status.isNotEmpty && status != 'ALL') 'status': status,
      };
      final res = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.adminControlJobs, queryParameters: qp).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminControlServices, queryParameters: qp).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminControlReviews).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminControlPortfolios).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminControlCategories).catchError((_) => emptyResp()),
      ]);
      if (res[0].data != null) {
        adminJobs = _extractMapList(res[0].data, const ['jobs', 'items', 'data']);
      }
      if (res[1].data != null) {
        adminServices =
            _extractMapList(res[1].data, const ['services', 'items', 'data']);
      }
      if (res[2].data != null) {
        adminReviews =
            _extractMapList(res[2].data, const ['reviews', 'items', 'data']);
      }
      if (res[3].data != null) {
        adminPortfolios =
            _extractMapList(res[3].data, const ['portfolios', 'items', 'data']);
      }
      if (res[4].data != null) {
        adminCategories =
            _extractMapList(res[4].data, const ['categories', 'items', 'data']);
      }
      _safeNotify();
    } catch (_) {}
  }

  Future<String?> moderateControlEntity({
    required String entityType,
    required String entityId,
    required String action,
    required String reason,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminControlModerate,
        data: {
          'entityType': entityType,
          'entityId': entityId,
          'action': action,
          'reason': reason.trim(),
        },
      );
      await fetchMarketplaceCatalogAdmin();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Moderation request failed.');
    }
  }

  Future<String?> upsertCategory({
    String? id,
    required String name,
    String? slug,
    String? description,
    List<String>? skills,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminControlCategories,
        data: {
          'id': ?id,
          'name': name.trim(),
          if (slug != null && slug.trim().isNotEmpty) 'slug': slug.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          if (skills != null && skills.isNotEmpty) 'skills': skills,
        },
      );
      await fetchMarketplaceCatalogAdmin();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not save category.');
    }
  }

  Future<void> fetchWorkAndSupportAdmin({String? status, String? search}) async {
    try {
      Response<dynamic> emptyResp() =>
          Response<dynamic>(requestOptions: RequestOptions());
      final res = await Future.wait([
        dio
            .get<dynamic>(
              ApiEndpoints.adminControlContracts,
              queryParameters: {
                if (status != null && status.isNotEmpty && status != 'ALL') 'status': status,
                if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
              },
            )
            .catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminControlTickets).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminControlReports).catchError((_) => emptyResp()),
      ]);
      if (res[0].data != null) {
        adminContracts =
            _extractMapList(res[0].data, const ['contracts', 'items', 'data']);
      }
      if (res[1].data != null) {
        supportTickets =
            _extractMapList(res[1].data, const ['tickets', 'items', 'data']);
      }
      if (res[2].data != null) {
        contentReports =
            _extractMapList(res[2].data, const ['reports', 'items', 'data']);
      }
      _safeNotify();
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> fetchContractDetail(String id) async {
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.adminControlContractDetail(id));
      if (res.data is Map<String, dynamic>) {
        selectedContractDetail = res.data as Map<String, dynamic>;
        _safeNotify();
        return selectedContractDetail;
      }
    } catch (_) {}
    return null;
  }

  Future<String?> updateSupportTicket(
    String id, {
    String? status,
    String? priority,
    String? resolutionNotes,
  }) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.adminControlTicket(id),
        data: {
          'status': ?status,
          'priority': ?priority,
          if (resolutionNotes != null) 'resolutionNotes': resolutionNotes.trim(),
        },
      );
      await fetchWorkAndSupportAdmin();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update ticket.');
    }
  }

  Future<String?> updateContentReport(
    String id, {
    required String status,
    required String resolutionNote,
  }) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.adminControlReport(id),
        data: {'status': status, 'resolutionNote': resolutionNote.trim()},
      );
      await fetchWorkAndSupportAdmin();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not resolve content report.');
    }
  }

  Future<String?> submitSupportTicket({
    required String subject,
    required String description,
    String category = 'GENERAL',
    String priority = 'MEDIUM',
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.supportTickets,
        data: {
          'subject': subject.trim(),
          'description': description.trim(),
          'category': category,
          'priority': priority,
        },
      );
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not submit support ticket.');
    }
  }

  Future<void> fetchFinanceOperationsAdmin({String? status, String? search}) async {
    try {
      Response<dynamic> emptyResp() =>
          Response<dynamic>(requestOptions: RequestOptions());
      final res = await Future.wait([
        dio
            .get<dynamic>(
              ApiEndpoints.adminMarketplacePayments,
              queryParameters: {
                if (status != null && status.isNotEmpty && status != 'ALL') 'status': status,
                if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
              },
            )
            .catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminMarketplacePayouts).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminMarketplaceRefunds).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminMarketplaceWebhooks).catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminMarketplaceInvoices).catchError((_) => emptyResp()),
      ]);
      if (res[0].data != null) {
        adminPayments =
            _extractMapList(res[0].data, const ['payments', 'items', 'data']);
      }
      if (res[1].data != null) {
        adminPayouts =
            _extractMapList(res[1].data, const ['payouts', 'items', 'data']);
      }
      if (res[2].data != null) {
        adminRefunds =
            _extractMapList(res[2].data, const ['refunds', 'items', 'data']);
      }
      if (res[3].data != null) {
        adminWebhooks = _extractMapList(
            res[3].data, const ['webhooks', 'events', 'items', 'data']);
      }
      if (res[4].data != null) {
        adminInvoices =
            _extractMapList(res[4].data, const ['invoices', 'items', 'data']);
      }
      _safeNotify();
    } catch (_) {}
  }

  Future<String?> reviewPayout(
    String payoutId, {
    required String action,
    required String reason,
    String? providerPayoutId,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminMarketplaceReviewPayout(payoutId),
        data: {
          'action': action,
          'reason': reason.trim(),
          if (providerPayoutId != null && providerPayoutId.trim().isNotEmpty)
            'providerPayoutId': providerPayoutId.trim(),
        },
      );
      await Future.wait([fetchFinanceOperationsAdmin(), fetchMarketplaceGovernance()]);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not review payout.');
    }
  }

  Future<String?> issueEscrowRefund(
    String paymentId, {
    required String reason,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminMarketplaceRefundPayment(paymentId),
        data: {'reason': reason.trim()},
      );
      await Future.wait([fetchFinanceOperationsAdmin(), fetchMarketplaceGovernance()]);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not issue refund.');
    }
  }

  Future<void> fetchSecurityAndSettingsAdmin({
    String? auditSearch,
    String? auditAction,
    String? auditTargetType,
  }) async {
    try {
      Response<dynamic> emptyResp() =>
          Response<dynamic>(requestOptions: RequestOptions());
      final res = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.adminControlSecurity).catchError((_) => emptyResp()),
        dio
            .get<dynamic>(
              ApiEndpoints.adminControlAuditLogs,
              queryParameters: {
                if (auditSearch != null && auditSearch.trim().isNotEmpty)
                  'search': auditSearch.trim(),
                if (auditAction != null && auditAction.isNotEmpty) 'action': auditAction,
                if (auditTargetType != null && auditTargetType.isNotEmpty)
                  'targetType': auditTargetType,
                'limit': 40,
              },
            )
            .catchError((_) => emptyResp()),
        dio.get<dynamic>(ApiEndpoints.adminControlSettings).catchError((_) => emptyResp()),
      ]);
      if (res[0].data is Map<String, dynamic>) {
        securityOverview = res[0].data as Map<String, dynamic>;
      }
      if (res[1].data != null) {
        filteredAuditLogs =
            _extractMapList(res[1].data, const ['logs', 'items', 'data']);
      }
      if (res[2].data != null) {
        platformSettings =
            _extractMapList(res[2].data, const ['settings', 'items', 'data']);
      }
      _safeNotify();
    } catch (_) {}
  }

  Future<String?> upsertPlatformSetting({
    required String key,
    required Map<String, dynamic> valueJson,
    String category = 'PLATFORM',
    String? reason,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.adminControlSettings,
        data: {
          'key': key.trim(),
          'valueJson': valueJson,
          'category': category,
          if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        },
      );
      await fetchSecurityAndSettingsAdmin();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not save setting.');
    }
  }

  Future<List<Map<String, dynamic>>> fetchStudentVerifications({
    String status = 'PENDING',
  }) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.adminStudentVerifications,
        queryParameters: status != 'ALL' ? {'status': status} : null,
      );
      if (res.data is List) {
        return (res.data as List).whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<String?> reviewStudentVerification({
    required String userId,
    required String status,
    String? notes,
  }) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.adminReviewStudentVerification(userId),
        data: {
          'status': status,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
      return null;
    } catch (e) {
      return 'Could not update student verification.';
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
