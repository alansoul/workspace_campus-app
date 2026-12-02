import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../models/freelance_models.dart';

final freelanceServiceProvider = ChangeNotifierProvider<FreelanceService>((ref) {
  final service = FreelanceService(dio: ref.watch(apiClientProvider));
  ref.onDispose(service.dispose);
  return service;
});

class FreelanceService extends ChangeNotifier {
  final Dio dio;
  bool _disposed = false;

  List<CampusGigModel> gigs = const [];
  List<EscrowContractModel> contracts = const [];
  List<MarketplaceJobModel> marketplaceJobs = const [];
  List<MarketplaceProposalModel> myProposals = const [];
  List<Map<String, dynamic>> organizations = const [];
  FinanceBalanceSummary financeSummary = const FinanceBalanceSummary();
  String activeWorkspaceMode = 'FREELANCER';
  bool isLoadingGigs = false;
  String? errorMessage;

  FreelanceService({
    required this.dio,
    bool autoInit = true,
  }) {
    if (autoInit && !_isWidgetTestEnvironment()) {
      fetchGigs();
    }
  }

  static bool _isWidgetTestEnvironment() {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return true;
    }
  }

  Future<void> fetchGigs() async {
    isLoadingGigs = true;
    errorMessage = null;
    _safeNotify();

    try {
      final results = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.gigs).catchError((_) => Response(requestOptions: RequestOptions())),
        dio.get<dynamic>(ApiEndpoints.freelanceContracts).catchError((_) => Response(requestOptions: RequestOptions())),
        dio.get<dynamic>(ApiEndpoints.jobs).catchError((_) => Response(requestOptions: RequestOptions())),
        dio.get<dynamic>(ApiEndpoints.myProposals).catchError((_) => Response(requestOptions: RequestOptions())),
        dio.get<dynamic>(ApiEndpoints.financeOverview).catchError((_) => Response(requestOptions: RequestOptions())),
        dio.get<dynamic>(ApiEndpoints.myOrganizations).catchError((_) => Response(requestOptions: RequestOptions())),
      ]);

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
      }

      final orgData = results[5].data;
      if (orgData is List) {
        organizations = orgData.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {
      errorMessage = 'Could not load live marketplace data right now.';
    } finally {
      isLoadingGigs = false;
      _safeNotify();
    }
  }

  Future<String?> switchWorkspaceMode(
    String mode, {
    String? organizationId,
  }) async {
    try {
      final resolvedOrgId = organizationId ??
          (mode == 'AGENCY' && organizations.isNotEmpty
              ? organizations.first['id'] as String?
              : null);
      await dio.post<dynamic>(
        ApiEndpoints.switchWorkspaceMode,
        data: {
          'mode': mode,
          'organizationId': ?resolvedOrgId,
        },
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

  Future<String?> fundMilestoneSandbox(String milestoneId, String provider) async {
    try {
      final orderRes = await dio.post<dynamic>(
        ApiEndpoints.milestoneFundOrder(milestoneId),
        data: {'provider': provider},
      );
      final data = orderRes.data;
      if (data is Map<String, dynamic> && data['payment'] is Map<String, dynamic>) {
        final paymentId = (data['payment'] as Map<String, dynamic>)['id'] as String?;
        if (paymentId != null) {
          await dio.post<dynamic>(ApiEndpoints.sandboxCapturePayment(paymentId));
        }
      }
      await fetchGigs();
      return null;
    } catch (_) {
      return 'Could not fund milestone escrow.';
    }
  }

  Future<String?> submitMilestoneDeliverable(
    String milestoneId,
    String notes,
  ) async {
    try {
      await dio.post<dynamic>(
        ApiEndpoints.milestoneDeliverables(milestoneId),
        data: {'notes': notes.trim()},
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

  Future<String?> releaseMilestonePayout(String milestoneId) async {
    try {
      await dio.post<dynamic>(ApiEndpoints.milestoneRelease(milestoneId));
      await fetchGigs();
      return null;
    } catch (_) {
      return 'Ensure deliverable is approved before releasing escrow.';
    }
  }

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

  Future<String?> requestWithdrawal(int amountRupees) async {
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

  Future<void> releaseDbEscrow(String escrowId) async {
    try {
      await dio.patch<dynamic>(ApiEndpoints.releaseEscrow(escrowId));
      await fetchGigs();
    } catch (_) {
      await fetchGigs();
    }
  }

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
        final created =
            CampusGigModel.fromJson(res.data as Map<String, dynamic>);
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
