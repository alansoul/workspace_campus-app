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
  List<EscrowContractModel> contracts = _seedContracts();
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

  static List<EscrowContractModel> _seedContracts() => const [
        EscrowContractModel(
          id: 'cnt-1',
          title: 'Next.js Campus Prototype Agreement',
          clientName: 'Bhaumik Singh',
          category: 'Fullstack',
          description:
              'Escrow holds ₹12,000 locked until PR approval criteria are satisfied.',
          totalAmount: 12000,
          milestones: [
            EscrowMilestoneModel(
              id: 'm1',
              title: 'Database & Auth API setup',
              amount: 5000,
              isCompleted: true,
            ),
            EscrowMilestoneModel(
              id: 'm2',
              title: 'Dashboard & real-time signaling',
              amount: 7000,
              isCompleted: false,
            ),
          ],
        ),
        EscrowContractModel(
          id: 'cnt-2',
          title: 'Campus Food Ordering Flutter UI',
          clientName: 'Prateek Sharma',
          category: 'Mobile App',
          description:
              'Mess delivery checkout flow and live status notification hooks.',
          totalAmount: 8500,
          milestones: [
            EscrowMilestoneModel(
              id: 'm3',
              title: 'Cart state & interactive screens',
              amount: 4000,
              isCompleted: true,
            ),
            EscrowMilestoneModel(
              id: 'm4',
              title: 'Order webhook settlement',
              amount: 4500,
              isCompleted: true,
            ),
          ],
        ),
      ];

  Future<void> fetchGigs() async {
    isLoadingGigs = true;
    errorMessage = null;
    _safeNotify();

    try {
      final results = await Future.wait([
        dio.get<dynamic>(ApiEndpoints.gigs),
        dio.get<dynamic>(ApiEndpoints.freelanceContracts),
      ]);
      final gigsData = results[0].data;
      if (gigsData is List) {
        gigs = gigsData
            .whereType<Map<String, dynamic>>()
            .map(CampusGigModel.fromJson)
            .toList();
      }
      final contractsData = results[1].data;
      if (contractsData is List && contractsData.isNotEmpty) {
        contracts = contractsData
            .whereType<Map<String, dynamic>>()
            .map(EscrowContractModel.fromApiContract)
            .toList();
      } else if (contractsData is List) {
        contracts = const [];
      }
    } catch (_) {
      errorMessage = 'Could not load live campus gigs right now.';
    } finally {
      isLoadingGigs = false;
      _safeNotify();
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
      releaseMilestone(escrowId, '$escrowId-m2');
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

  void createContract({
    required String title,
    required String clientName,
    required String category,
    required String description,
    required int amount,
  }) {
    final safeAmount = amount < 50 ? 50 : amount;
    final idPrefix = DateTime.now().millisecondsSinceEpoch;
    final splitA = (safeAmount * 0.4).round();
    final splitB = safeAmount - splitA;

    final created = EscrowContractModel(
      id: 'cnt-$idPrefix',
      title: title.trim(),
      clientName: clientName.trim(),
      category: category,
      description: description.trim().isEmpty
          ? 'Deliverables governed by milestone escrow release.'
          : description.trim(),
      totalAmount: safeAmount,
      milestones: [
        EscrowMilestoneModel(
          id: 'ms-a-$idPrefix',
          title: 'Milestone 1: Prototype Deliverable',
          amount: splitA,
        ),
        EscrowMilestoneModel(
          id: 'ms-b-$idPrefix',
          title: 'Milestone 2: Final Sign-off',
          amount: splitB,
        ),
      ],
    );
    contracts = [created, ...contracts];
    _safeNotify();
  }

  void releaseMilestone(String contractId, String milestoneId) {
    contracts = contracts.map((contract) {
      if (contract.id != contractId) return contract;
      return contract.copyWith(
        milestones: contract.milestones
            .map(
              (ms) => ms.id == milestoneId ? ms.copyWith(isCompleted: true) : ms,
            )
            .toList(),
      );
    }).toList();
    _safeNotify();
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
