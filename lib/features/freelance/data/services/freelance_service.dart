// ============================================================================
// freelance_service.dart
// Purpose: Central Riverpod `ChangeNotifier` state store and REST API client
//   for the Freelance Hub (campus gigs, marketplace jobs, proposals, escrow
//   contracts, milestones, payouts, talent discovery, profiles, and agencies).
// Role in app: Exposed via `freelanceServiceProvider` and consumed across
//   dashboard mode switchers and freelance/client/agency UI screens, using
//   `apiClientProvider` (`Dio`) to sync with `ApiEndpoints`.
// ============================================================================

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../models/freelance_models.dart';

/// Riverpod provider exposing the shared `FreelanceService` instance backed
/// by `apiClientProvider`.
final freelanceServiceProvider = ChangeNotifierProvider<FreelanceService>((
  ref,
) {
  return FreelanceService(dio: ref.watch(apiClientProvider));
});

/// Holds client-side freelance marketplace state and dispatches authenticated
/// REST calls for gigs, jobs, proposals, milestones, escrow, payouts, and orgs.
class FreelanceService extends ChangeNotifier {
  final Dio dio;
  bool _disposed = false;

  List<CampusGigModel> gigs = const [];
  List<EscrowContractModel> contracts = const [];
  List<MarketplaceJobModel> marketplaceJobs = const [];
  List<MarketplaceJobModel> myJobs = const [];
  Set<String> savedJobIds = const {};
  List<MarketplaceProposalModel> myProposals = const [];
  List<MarketplaceProposalModel> selectedJobProposals = const [];
  String? selectedJobId;
  List<PublicTalentModel> publicTalent = const [];
  List<PublicTalentModel> savedTalent = const [];
  Set<String> savedTalentUserIds = const {};
  List<Map<String, dynamic>> organizations = const [];
  Map<String, dynamic>? selectedOrgDetail;
  FinanceBalanceSummary financeSummary = const FinanceBalanceSummary();
  List<Map<String, dynamic>> payments = const [];
  List<Map<String, dynamic>> payouts = const [];
  List<Map<String, dynamic>> invoices = const [];
  List<Map<String, dynamic>> providerAccounts = const [];
  RoleAnalyticsModel analytics = const RoleAnalyticsModel();
  List<Map<String, dynamic>> reviewsReceived = const [];
  List<Map<String, dynamic>> reviewsAuthored = const [];
  double reviewsAverageRating = 0;
  Map<String, dynamic>? freelancerProfile;
  Map<String, dynamic>? clientProfile;
  Map<String, dynamic>? profileAccount;
  List<Map<String, dynamic>> portfolioProjects = const [];
  Map<String, dynamic>? profileCompleteness;
  String activeWorkspaceMode = 'FREELANCER';
  bool isLoadingGigs = false;
  String? errorMessage;

  /// Creates the service and triggers an initial data load when `autoInit` is
  /// true outside widget test bindings.
  FreelanceService({required this.dio, bool autoInit = true}) {
    if (autoInit && !_isWidgetTestEnvironment()) {
      fetchGigs();
    }
  }

  /// Returns true when running inside `flutter_test` so constructors do not
  /// fire live network requests during widget tests.
  static bool _isWidgetTestEnvironment() {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return true;
    }
  }

  /// Reloads all freelance marketplace data without toggling loading indicators.
  Future<void> refreshSilently() => fetchGigs(silent: true);

  /// Fetches gigs, contracts, jobs, proposals, finance balances, agencies,
  /// talent lists, analytics, reviews, and profile metadata in parallel.
  ///
  /// When `silent` is false, sets `isLoadingGigs` and clears `errorMessage`.
  Future<void> fetchGigs({bool silent = false}) async {
    if (!silent) {
      isLoadingGigs = true;
      errorMessage = null;
      _safeNotify();
    }

    try {
      // Fallback empty response so one failing endpoint does not abort the batch.
      Response<dynamic> safeResponse() =>
          Response<dynamic>(requestOptions: RequestOptions());
      // Execute all dashboard reads concurrently to minimize load latency.
      final results = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.gigs).catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.freelanceContracts)
            .catchError((_) => safeResponse()),
        dio.get<dynamic>(ApiEndpoints.jobs).catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.myProposals)
            .catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.financeOverview)
            .catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.myOrganizations)
            .catchError((_) => safeResponse()),
        dio
            .get<dynamic>(
              ApiEndpoints.jobs,
              queryParameters: {'mine': true, 'limit': 30},
            )
            .catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.savedJobs)
            .catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.publicTalent)
            .catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.savedTalent)
            .catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.freelanceAnalytics)
            .catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.freelanceReviews)
            .catchError((_) => safeResponse()),
        dio
            .get<dynamic>(ApiEndpoints.profilesMe)
            .catchError((_) => safeResponse()),
      ]);

      // Parse each parallel response slot defensively before updating state.
      final gigsData = results[0].data;
      if (gigsData is List) {
        gigs = gigsData
            .whereType<Map<String, dynamic>>()
            .map(CampusGigModel.fromJson)
            .toList();
      }

      final contractsData = results[1].data;
      if (contractsData is List) {
        contracts = contractsData
            .whereType<Map<String, dynamic>>()
            .map(EscrowContractModel.fromApiContract)
            .toList();
      }

      final jobsData = results[2].data;
      if (jobsData is Map<String, dynamic> && jobsData['items'] is List) {
        marketplaceJobs = (jobsData['items'] as List)
            .whereType<Map<String, dynamic>>()
            .map(MarketplaceJobModel.fromJson)
            .toList();
      }

      final propData = results[3].data;
      if (propData is List) {
        myProposals = propData
            .whereType<Map<String, dynamic>>()
            .map(MarketplaceProposalModel.fromJson)
            .toList();
      }

      final finData = results[4].data;
      if (finData is Map<String, dynamic>) {
        financeSummary = FinanceBalanceSummary.fromOverviewJson(finData);
        final rawPay = finData['payments'];
        payments = rawPay is List
            ? rawPay.whereType<Map<String, dynamic>>().toList()
            : const [];
        final rawPo = finData['payouts'];
        payouts = rawPo is List
            ? rawPo.whereType<Map<String, dynamic>>().toList()
            : const [];
        final rawInv = finData['invoices'];
        invoices = rawInv is List
            ? rawInv.whereType<Map<String, dynamic>>().toList()
            : const [];
        final rawAcc = finData['providerAccounts'];
        providerAccounts = rawAcc is List
            ? rawAcc.whereType<Map<String, dynamic>>().toList()
            : const [];
      }

      final orgData = results[5].data;
      if (orgData is List) {
        organizations = orgData.whereType<Map<String, dynamic>>().toList();
      }

      // Preselect the first posted job so client proposal tabs stay populated.
      final myJobsData = results[6].data;
      if (myJobsData is Map<String, dynamic> && myJobsData['items'] is List) {
        myJobs = (myJobsData['items'] as List)
            .whereType<Map<String, dynamic>>()
            .map(MarketplaceJobModel.fromJson)
            .toList();
        if (myJobs.isNotEmpty) {
          selectedJobId ??= myJobs.first.id;
        }
      }

      final savedJobsData = results[7].data;
      if (savedJobsData is List) {
        savedJobIds = savedJobsData
            .whereType<Map<String, dynamic>>()
            .map(
              (e) =>
                  (e['job'] as Map<String, dynamic>?)?['id']?.toString() ?? '',
            )
            .where((id) => id.isNotEmpty)
            .toSet();
      }

      final talentData = results[8].data;
      if (talentData is Map<String, dynamic> && talentData['items'] is List) {
        publicTalent = (talentData['items'] as List)
            .whereType<Map<String, dynamic>>()
            .map(PublicTalentModel.fromJson)
            .toList();
      }

      final savedTalentData = results[9].data;
      if (savedTalentData is List) {
        savedTalent = savedTalentData
            .whereType<Map<String, dynamic>>()
            .map(PublicTalentModel.fromJson)
            .toList();
        savedTalentUserIds = savedTalent.map((t) => t.userId).toSet();
      }

      final analyticsData = results[10].data;
      if (analyticsData is Map<String, dynamic>) {
        analytics = RoleAnalyticsModel.fromJson(analyticsData);
      }

      final reviewsData = results[11].data;
      if (reviewsData is Map<String, dynamic>) {
        final rec = reviewsData['received'];
        final auth = reviewsData['authored'];
        reviewsReceived = rec is List
            ? rec.whereType<Map<String, dynamic>>().toList()
            : const [];
        reviewsAuthored = auth is List
            ? auth.whereType<Map<String, dynamic>>().toList()
            : const [];
        reviewsAverageRating =
            (reviewsData['averageRating'] as num?)?.toDouble() ?? 0.0;
      }

      final profData = results[12].data;
      if (profData is Map<String, dynamic>) {
        profileAccount = Map<String, dynamic>.from(profData);
        freelancerProfile =
            profData['freelancerProfile'] as Map<String, dynamic>?;
        clientProfile = profData['clientProfile'] as Map<String, dynamic>?;
        final pfList = profData['portfolioProjects'];
        portfolioProjects = pfList is List
            ? pfList.whereType<Map<String, dynamic>>().toList()
            : const [];
        profileCompleteness = profData['completeness'] as Map<String, dynamic>?;
        final mode = profData['activeWorkspaceMode'] as String?;
        if (mode != null && mode.isNotEmpty) {
          activeWorkspaceMode = mode;
        }
      }

      // Load proposals for whichever job is currently selected in the console.
      if (selectedJobId != null) {
        await fetchJobProposals(selectedJobId!);
      }
    } catch (_) {
      errorMessage = 'Could not load live marketplace data right now.';
    } finally {
      // Always clear loading spinner and notify listeners even on failure.
      isLoadingGigs = false;
      _safeNotify();
    }
  }

  /// Switches the active workspace role (`FREELANCER`, `CLIENT`, `AGENCY`, or
  /// `ADMIN`) on the server and updates `activeWorkspaceMode`.
  ///
  /// Returns `null` on success or a user-facing error message on failure.
  Future<String?> switchWorkspaceMode(
    String mode, {
    String? organizationId,
  }) async {
    try {
      // Default to the user's first agency when switching to AGENCY without an ID.
      final resolvedOrgId =
          organizationId ??
          (mode == 'AGENCY' && organizations.isNotEmpty
              ? organizations.first['id'] as String?
              : null);
      await dio.post<dynamic>(
        ApiEndpoints.switchWorkspaceMode,
        data: {'mode': mode, 'organizationId': ?resolvedOrgId},
      );
      activeWorkspaceMode = mode;
      _safeNotify();
      return null;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not switch workspace mode.';
    } catch (_) {
      return 'Could not switch workspace mode.';
    }
  }

  /// Submits a freelancer proposal for marketplace job `jobId`.
  ///
  /// Converts `bidRupees` (clamped to at least 10) into minor currency units
  /// (paise) and refreshes marketplace state on success.
  Future<String?> submitJobProposal({
    required String jobId,
    required int bidRupees,
    required String coverLetter,
    int deliveryDays = 7,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.jobProposals(jobId),
        data: {
          'bidAmountMinor': (bidRupees < 10 ? 10 : bidRupees) * 100,
          'coverLetter': coverLetter.trim(),
          'deliveryDays': deliveryDays < 1 ? 1 : deliveryDays,
        },
      );
      await fetchGigs();
      return null;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not submit job proposal.';
    } catch (_) {
      return 'Could not submit job proposal.';
    }
  }

  /// Publishes a new client milestone project brief to the marketplace.
  ///
  /// Converts rupee min/max budgets to minor currency units (`* 100`).
  Future<String?> publishMarketplaceJob({
    required String title,
    required String description,
    required int budgetMinRupees,
    required int budgetMaxRupees,
    required String category,
    String scope = 'GLOBAL',
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.jobs,
        data: {
          'title': title.trim(),
          'description': description.trim(),
          'category': category,
          'contractType': 'MILESTONE',
          'budgetMinMinor': budgetMinRupees * 100,
          'budgetMaxMinor': budgetMaxRupees * 100,
          'visibilityScope': scope,
          'requiredSkills': [category],
        },
      );
      await fetchGigs();
      return null;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not publish project brief.';
    } catch (_) {
      return 'Could not publish project brief.';
    }
  }

  /// Funds `milestoneId` escrow via a two-step sandbox flow: creates a payment
  /// order with `provider` and immediately triggers sandbox capture if present.
  Future<String?> fundMilestoneSandbox(
    String milestoneId,
    String provider,
  ) async {
    try {
      // Step 1: Create the escrow funding order on the backend.
      final orderRes = await dio.post<dynamic>(
        ApiEndpoints.milestoneFundOrder(milestoneId),
        data: {'provider': provider},
      );
      final data = orderRes.data;
      // Step 2: Auto-capture the sandbox payment when an order payment ID exists.
      if (data is Map<String, dynamic> &&
          data['payment'] is Map<String, dynamic>) {
        final paymentId =
            (data['payment'] as Map<String, dynamic>)['id'] as String?;
        if (paymentId != null) {
          await dio.post<dynamic>(
            ApiEndpoints.sandboxCapturePayment(paymentId),
          );
        }
      }
      await fetchGigs();
      return null;
    } catch (_) {
      return 'Could not fund milestone escrow.';
    }
  }

  /// Uploads a deliverable file from `filePath` as multipart form data and
  /// returns the uploaded file metadata map, or `null` on failure.
  Future<Map<String, dynamic>?> uploadFreelanceFile(
    String filePath,
    String fileName,
  ) async {
    try {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath, filename: fileName),
      });
      final res = await dio.post<dynamic>('/freelance/upload', data: form);
      if (res.data is Map<String, dynamic>) {
        return res.data as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Submits milestone work `notes` and optional `fileRefs` for `milestoneId`.
  Future<String?> submitMilestoneDeliverable(
    String milestoneId,
    String notes, {
    List<Map<String, dynamic>>? fileRefs,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.milestoneDeliverables(milestoneId),
        data: {
          'notes': notes.trim(),
          if (fileRefs != null && fileRefs.isNotEmpty) 'fileRefs': fileRefs,
        },
      );
      await fetchGigs();
      return null;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not submit milestone deliverable.';
    } catch (_) {
      return 'Could not submit milestone deliverable.';
    }
  }

  /// Records a client review `decision` (e.g. approve or request changes)
  /// with optional `feedback` on `milestoneId`.
  Future<String?> reviewMilestoneDeliverable(
    String milestoneId,
    String decision, {
    String? feedback,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.milestoneReview(milestoneId),
        data: {
          'decision': decision,
          if (feedback != null && feedback.trim().isNotEmpty)
            'feedback': feedback.trim(),
        },
      );
      await fetchGigs();
      return null;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not review milestone deliverable.';
    } catch (_) {
      return 'Could not review milestone deliverable.';
    }
  }

  /// Releases funded escrow payout for an approved `milestoneId`.
  Future<String?> releaseMilestonePayout(String milestoneId) async {
    try {
      await dio.post<dynamic>(ApiEndpoints.milestoneRelease(milestoneId));
      await fetchGigs();
      return null;
    } catch (_) {
      return 'Ensure deliverable is approved before releasing escrow.';
    }
  }

  /// Links a sandbox Razorpay Route beneficiary payout account (`externalAccountId`).
  Future<String?> registerSandboxPayoutAccount(String externalAccountId) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.providerAccounts,
        data: {
          'provider': 'RAZORPAY_ROUTE',
          'externalAccountId': externalAccountId.trim(),
          'maskedBankLast4': '4242',
        },
      );
      await fetchGigs();
      return null;
    } catch (_) {
      return 'Could not link beneficiary payout account.';
    }
  }

  /// Requests a payout withdrawal of `amountRupees` to the primary linked
  /// provider account, converting rupees to minor units (`* 100`).
  Future<String?> requestWithdrawal(int amountRupees) async {
    // Guard against withdrawing before a payout account has been registered.
    final accId = financeSummary.primaryProviderAccountId;
    if (accId == null) {
      return 'Link a payout account first.';
    }
    try {
      await dio.post<dynamic>(
        ApiEndpoints.withdrawPayout,
        data: {
          'providerAccountId': accId,
          'amountMinor': amountRupees * 100,
          'currency': 'INR',
        },
      );
      await fetchGigs();
      return null;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Withdrawal declined by ledger guard.';
    } catch (_) {
      return 'Withdrawal request failed.';
    }
  }

  /// Submits a proposal on a campus gig (`gigId`) with `bidAmount` clamped to >= 50.
  Future<String?> submitProposal({
    required String gigId,
    required int bidAmount,
    required String coverLetter,
    int deliveryDays = 5,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.gigProposals(gigId),
        data: {
          'bidAmount': bidAmount < 50 ? 50 : bidAmount,
          'coverLetter': coverLetter.trim(),
          'deliveryDays': deliveryDays < 1 ? 1 : deliveryDays,
        },
      );
      await fetchGigs();
      return null;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not submit proposal.';
    } catch (_) {
      return 'Could not submit proposal.';
    }
  }

  /// Accepts `proposalId` on campus gig `gigId`, locking funds into escrow.
  Future<String?> acceptProposal(String gigId, String proposalId) async {
    try {
      await dio.post<dynamic>(ApiEndpoints.acceptProposal(gigId, proposalId));
      await fetchGigs();
      return null;
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Could not lock escrow for this proposal.';
    } catch (_) {
      return 'Could not lock escrow for this proposal.';
    }
  }

  /// Releases a campus gig escrow record (`escrowId`) and refreshes local state
  /// even if the request fails so the UI stays consistent with the server.
  Future<void> releaseDbEscrow(String escrowId) async {
    try {
      await dio.patch<dynamic>(ApiEndpoints.releaseEscrow(escrowId));
      await fetchGigs();
    } catch (_) {
      await fetchGigs();
    }
  }

  /// Creates a new campus gig (`budget` clamped to >= 50) and prepends it to `gigs`.
  Future<String?> postGig({
    required String title,
    required String description,
    required int budget,
    required String category,
  }) async {
    try {
      final res = await dio.post<dynamic>(
        ApiEndpoints.gigs,
        data: {
          'title': title.trim(),
          'description': description.trim(),
          'budget': budget < 50 ? 50 : budget,
          'category': category,
        },
      );
      if (res.data is Map<String, dynamic>) {
        final created = CampusGigModel.fromJson(
          res.data as Map<String, dynamic>,
        );
        // Prepend immediately so the newly posted gig appears at the top.
        gigs = [created, ...gigs];
        _safeNotify();
        return null;
      }
      return 'Unexpected response posting gig.';
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? (e.response?.data as Map)['message']?.toString()
          : null;
      return msg ?? 'Failed to publish campus gig.';
    } catch (_) {
      return 'Failed to publish campus gig.';
    }
  }

  /// Notifies listeners only while this service has not been disposed.
  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Extracts a readable backend `message` (string or list of validation
  /// errors) from a `DioException`, or returns `fallback` if unavailable.
  String _extractDioError(Object e, String fallback) {
    if (e is DioException && e.response?.data is Map) {
      final msg = (e.response!.data as Map)['message'];
      if (msg is List && msg.isNotEmpty) return msg.join(', ');
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString();
      }
    }
    return fallback;
  }

  /// Updates the lifecycle `status` of marketplace job `jobId`.
  Future<String?> updateJobStatus(String jobId, String status) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.jobDetail(jobId),
        data: {'status': status},
      );
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update project status.');
    }
  }

  /// Loads all proposals submitted to `jobId` into `selectedJobProposals`.
  Future<void> fetchJobProposals(String jobId) async {
    selectedJobId = jobId;
    try {
      final res = await dio.get<dynamic>(ApiEndpoints.jobProposals(jobId));
      if (res.data is List) {
        selectedJobProposals = (res.data as List)
            .whereType<Map<String, dynamic>>()
            .map(MarketplaceProposalModel.fromJson)
            .toList();
      } else {
        selectedJobProposals = const [];
      }
    } catch (_) {
      // Clear stale proposals if the fetch fails.
      selectedJobProposals = const [];
    }
    _safeNotify();
  }

  /// Updates a proposal's review `status` (e.g. shortlisted/rejected) and
  /// refreshes `selectedJobProposals`.
  Future<String?> updateProposalStatus(String proposalId, String status) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.proposalStatus(proposalId),
        data: {'status': status},
      );
      if (selectedJobId != null) {
        await fetchJobProposals(selectedJobId!);
      }
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update proposal status.');
    }
  }

  /// Accepts marketplace proposal `proposalId` and converts it into an active contract.
  Future<String?> acceptJobProposal(String proposalId) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.acceptJobProposal(proposalId),
        data: {},
      );
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not accept proposal into contract.');
    }
  }

  /// Toggles bookmark state for marketplace job `jobId` and updates `savedJobIds`.
  Future<String?> toggleSaveJob(String jobId) async {
    final alreadySaved = savedJobIds.contains(jobId);
    try {
      if (alreadySaved) {
        await dio.delete<dynamic>(ApiEndpoints.saveJob(jobId));
        savedJobIds = {...savedJobIds}..remove(jobId);
      } else {
        await dio.post<dynamic>(ApiEndpoints.saveJob(jobId));
        savedJobIds = {...savedJobIds, jobId};
      }
      _safeNotify();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not bookmark job.');
    }
  }

  /// Adds or removes talent `userId` from the client's saved shortlist with an optional `note`.
  Future<String?> toggleSaveTalent(String userId, {String? note}) async {
    final alreadySaved = savedTalentUserIds.contains(userId);
    try {
      if (alreadySaved) {
        await dio.delete<dynamic>(ApiEndpoints.saveTalent(userId));
      } else {
        await dio.post<dynamic>(
          ApiEndpoints.saveTalent(userId),
          data: {
            if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          },
        );
      }
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update saved shortlist.');
    }
  }

  /// Searches the public talent directory by optional `search` query and `scope`.
  Future<void> fetchPublicTalent({
    String? search,
    String scope = 'GLOBAL',
  }) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.publicTalent,
        queryParameters: {
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          'scope': scope,
        },
      );
      if (res.data is Map<String, dynamic> && res.data['items'] is List) {
        publicTalent = (res.data['items'] as List)
            .whereType<Map<String, dynamic>>()
            .map(PublicTalentModel.fromJson)
            .toList();
      }
    } catch (_) {}
    _safeNotify();
  }

  /// Convenience wrapper that builds a freelancer profile payload (converting
  /// `hourlyRateRupees` to minor units) and calls `upsertFullFreelancerProfile`.
  Future<String?> upsertFreelancerProfile({
    required String headline,
    required int hourlyRateRupees,
    required List<String> skills,
    String? bio,
    String experienceLevel = 'INTERMEDIATE',
    String availability = 'AVAILABLE',
  }) async {
    return upsertFullFreelancerProfile({
      'headline': headline.trim(),
      'hourlyRateMinor': (hourlyRateRupees < 0 ? 0 : hourlyRateRupees) * 100,
      'skills': skills,
      if (bio != null && bio.trim().isNotEmpty) 'bio': bio.trim(),
      'experienceLevel': experienceLevel,
      'availability': availability,
    });
  }

  /// Creates or updates the full freelancer profile with `payload` and silently refreshes state.
  Future<String?> upsertFullFreelancerProfile(
    Map<String, dynamic> payload,
  ) async {
    try {
      await dio.put<dynamic>(ApiEndpoints.freelancerProfile, data: payload);
      await fetchGigs(silent: true);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not save full freelancer profile.');
    }
  }

  /// Updates whether the freelancer profile is published (`isPublished`) and its `profileVisibility`.
  Future<String?> publishFreelancerProfile({
    bool? isPublished,
    String? profileVisibility,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.publishFreelancerProfile,
        data: {
          if (isPublished != null) 'isPublished': isPublished,
          if (profileVisibility != null) 'profileVisibility': profileVisibility,
        },
      );
      await fetchGigs(silent: true);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update publish visibility.');
    }
  }

  /// Fetches a public freelancer portfolio by `slugOrUserId`, or `null` if unavailable.
  Future<Map<String, dynamic>?> fetchPublicPortfolioProfile(
    String slugOrUserId,
  ) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.publicPortfolioProfile(slugOrUserId),
      );
      if (res.data is Map<String, dynamic>) {
        return res.data as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  /// Uploads profile image bytes (`bytes`, `fileName`) tagged with `mediaRole`
  /// and returns the resulting `fileUrl` or `null` on failure.
  Future<String?> uploadProfileMedia({
    required List<int> bytes,
    required String fileName,
    required String mediaRole,
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
        'mediaRole': mediaRole,
      });
      final res = await dio.post<dynamic>(
        ApiEndpoints.uploadProfileMedia,
        data: formData,
      );
      if (res.data is Map<String, dynamic>) {
        return res.data['fileUrl']?.toString();
      }
    } catch (_) {}
    return null;
  }

  /// Creates a new portfolio project or patches an existing one when `projectId` is provided.
  Future<String?> savePortfolioProject({
    String? projectId,
    required Map<String, dynamic> payload,
  }) async {
    try {
      if (projectId != null && projectId.isNotEmpty) {
        await dio.patch<dynamic>(
          ApiEndpoints.portfolioById(projectId),
          data: payload,
        );
      } else {
        await dio.post<dynamic>(ApiEndpoints.portfolio, data: payload);
      }
      await fetchGigs(silent: true);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not save portfolio project.');
    }
  }

  /// Deletes the portfolio project identified by `projectId`.
  Future<String?> deletePortfolioProject(String projectId) async {
    try {
      await dio.delete<dynamic>(ApiEndpoints.portfolioById(projectId));
      await fetchGigs(silent: true);
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not delete portfolio project.');
    }
  }

  /// Creates or updates the user's client company profile.
  Future<String?> upsertClientProfile({
    required String companyName,
    String? industry,
    String? website,
    String? companyDescription,
  }) async {
    try {
      await dio.put<dynamic>(
        ApiEndpoints.clientProfile,
        data: {
          'companyName': companyName.trim(),
          if (industry != null && industry.trim().isNotEmpty)
            'industry': industry.trim(),
          if (website != null && website.trim().isNotEmpty)
            'website': website.trim(),
          if (companyDescription != null &&
              companyDescription.trim().isNotEmpty)
            'companyDescription': companyDescription.trim(),
        },
      );
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update client profile.');
    }
  }

  /// Marks `milestoneId` as in-progress so the freelancer can begin delivery.
  Future<String?> startMilestoneWork(String milestoneId) async {
    try {
      await dio.post<dynamic>(ApiEndpoints.milestoneStart(milestoneId));
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not start milestone.');
    }
  }

  /// Adds a sprint task with `title` and `priority` to `contractId`.
  Future<String?> createContractTask(
    String contractId,
    String title, {
    String priority = 'MEDIUM',
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.contractTasks(contractId),
        data: {'title': title.trim(), 'priority': priority},
      );
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not create sprint task.');
    }
  }

  /// Moves sprint `taskId` under `contractId` to a new `status`.
  Future<String?> updateContractTaskStatus(
    String contractId,
    String taskId,
    String status,
  ) async {
    try {
      await dio.patch<dynamic>(
        ApiEndpoints.contractTaskById(contractId, taskId),
        data: {'status': status},
      );
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not update task status.');
    }
  }

  /// Logs a worked duration of `minutes` and optional `note` on `contractId`,
  /// back-calculating the UTC `startedAt` timestamp from `DateTime.now()`.
  Future<String?> logContractTime(
    String contractId,
    int minutes,
    String note,
  ) async {
    try {
      final now = DateTime.now().toUtc();
      final startedAt = now
          .subtract(Duration(minutes: minutes))
          .toIso8601String();
      await dio.post<dynamic>(
        ApiEndpoints.contractTimeEntries(contractId),
        data: {
          'startedAt': startedAt,
          'durationMinutes': minutes,
          if (note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not log work session.');
    }
  }

  /// Publishes a `rating` and `comment` review for `contractId`.
  Future<String?> submitContractReview(
    String contractId,
    int rating,
    String comment,
  ) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.contractReviews(contractId),
        data: {'rating': rating, 'comment': comment.trim()},
      );
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not publish review.');
    }
  }

  /// Opens an escrow dispute on `contractId` with `reason` and `evidenceNotes`.
  Future<String?> openContractDispute(
    String contractId,
    String reason,
    String evidenceNotes,
  ) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.contractDisputes(contractId),
        data: {'reason': reason.trim(), 'evidenceNotes': evidenceNotes.trim()},
      );
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not open escrow dispute.');
    }
  }

  /// Creates a new agency organization with `name`, lowercase `slug`, optional
  /// `description`, and `specializations`.
  Future<String?> createOrganization({
    required String name,
    required String slug,
    String? description,
    List<String> specializations = const ['Engineering'],
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.organizations,
        data: {
          'name': name.trim(),
          'slug': slug.trim().toLowerCase(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          'specializations': specializations,
        },
      );
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not create agency organization.');
    }
  }

  /// Fetches detailed roster and metrics for agency `orgId` into `selectedOrgDetail`.
  Future<void> fetchOrganizationOverview(String orgId) async {
    try {
      final res = await dio.get<dynamic>(
        ApiEndpoints.organizationOverview(orgId),
      );
      if (res.data is Map<String, dynamic>) {
        selectedOrgDetail = res.data as Map<String, dynamic>;
        _safeNotify();
      }
    } catch (_) {}
  }

  /// Invites a member by `email` with `role` and `revenueShareBps` to agency `orgId`.
  Future<String?> inviteOrganizationMember({
    required String orgId,
    required String email,
    required String role,
    required int revenueShareBps,
  }) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.organizationMembers(orgId),
        data: {
          'email': email.trim(),
          'role': role,
          'revenueShareBps': revenueShareBps,
        },
      );
      await fetchOrganizationOverview(orgId);
      await fetchGigs();
      return null;
    } catch (e) {
      return _extractDioError(e, 'Could not invite member.');
    }
  }

  /// Marks this service disposed so in-flight async calls never notify listeners.
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
