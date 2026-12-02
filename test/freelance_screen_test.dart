import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_mobile/features/freelance/data/models/freelance_models.dart';
import 'package:campus_mobile/features/freelance/data/services/freelance_service.dart';
import 'package:campus_mobile/features/freelance/presentation/screens/campus_freelance_screen.dart';

void main() {
  test('CampusGigModel and MarketplaceJobModel parse API JSON cleanly', () {
    final gig = CampusGigModel.fromJson({
      'id': 'gig-1',
      'title': 'Hostel Mess Portal',
      'description': 'Flutter + NestJS feedback portal',
      'budget': 4500,
      'category': 'Mobile App',
      'client': {'fullName': 'Mess Committee'},
      'proposals': [
        {'id': 'p-1'},
        {'id': 'p-2'},
      ],
    });

    expect(gig.clientName, 'Mess Committee');
    expect(gig.proposalCount, 2);

    final job = MarketplaceJobModel.fromJson({
      'id': 'job-1',
      'title': 'Double-Entry Billing Microservice',
      'description': 'Build Razorpay & Cashfree webhooks in NestJS.',
      'category': 'Fullstack & Backend Engineering',
      'contractType': 'MILESTONE',
      'budgetMinMinor': 500000,
      'budgetMaxMinor': 1000000,
      'currency': 'INR',
      'experienceLevel': 'EXPERT',
      'visibilityScope': 'GLOBAL',
      'requiredSkills': ['NestJS', 'PostgreSQL'],
      'proposalCount': 3,
      'match': {'score': 92},
    });

    expect(job.budgetMinRupees, 5000);
    expect(job.budgetMaxRupees, 10000);
    expect(job.matchScore, 92);

    const contracts = [
      EscrowContractModel(
        id: 'c1',
        title: 'API Setup',
        clientName: 'Dr. Rao',
        category: 'Fullstack',
        description: 'Setup auth + routes',
        totalAmount: 10000,
        milestones: [
          EscrowMilestoneModel(id: 'm1', title: 'M1', amount: 4000, isCompleted: true),
          EscrowMilestoneModel(id: 'm2', title: 'M2', amount: 6000, isCompleted: false),
        ],
      ),
    ];

    final metrics = computeFreelanceMetrics(contracts, [gig]);
    expect(metrics.totalEscrowVolume, 10000);
    expect(metrics.releasedVolume, 4000);
    expect(metrics.openGigsCount, 1);
    expect(metrics.settledContractsCount, 0);
  });

  testWidgets('CampusFreelanceScreen renders live gigs and zero fabricated seed contracts', (
    tester,
  ) async {
    final service = FreelanceService(dio: Dio(), autoInit: false);
    service.gigs = const [
      CampusGigModel(
        id: 'gig-1',
        title: 'Campus Bus Tracker UI',
        description: 'Design & Flutter map screen',
        budget: 5500,
        category: 'Mobile App',
        clientName: 'Transport Club',
        proposalCount: 3,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          freelanceServiceProvider.overrideWith((ref) => service),
        ],
        child: const MaterialApp(
          home: CampusFreelanceScreen(),
        ),
      ),
    );

    expect(find.text('Campus Freelance Hub'), findsOneWidget);
    expect(find.text('Campus Bus Tracker UI'), findsOneWidget);
    expect(find.text('Open Gigs (1)'), findsOneWidget);
    expect(find.text('Escrow Vaults (0)'), findsOneWidget);
    expect(find.text('Freelancer'), findsOneWidget);
    expect(find.text('Client'), findsOneWidget);
    expect(find.text('Wallet'), findsOneWidget);
  });

  test('fromApiContract treats only SETTLED milestones as completed and floors availableRupees', () {
    final contract = EscrowContractModel.fromApiContract({
      'id': 'ctr-1',
      'title': 'Mobile API Sync',
      'contractType': 'MILESTONE',
      'agreedPriceMinor': 500000,
      'status': 'ACTIVE',
      'client': {'fullName': 'Client A'},
      'milestones': [
        {
          'id': 'ms-approved',
          'title': 'Approved Phase',
          'amountMinor': 250000,
          'status': 'APPROVED',
        },
        {
          'id': 'ms-settled',
          'title': 'Settled Phase',
          'amountMinor': 250000,
          'status': 'SETTLED',
        },
      ],
    });

    expect(contract.isSettled, isFalse);
    expect(contract.milestones[0].isCompleted, isFalse);
    expect(contract.milestones[1].isCompleted, isTrue);

    const summary = FinanceBalanceSummary(availableBalanceMinor: 199, withdrawnTotalMinor: 0);
    expect(summary.availableRupees, 1);
  });

  testWidgets('Marketplace tab renders Apply action button on open jobs', (tester) async {
    final service = FreelanceService(dio: Dio(), autoInit: false);
    service.marketplaceJobs = const [
      MarketplaceJobModel(
        id: 'job-apply-1',
        title: 'Flutter Escrow Flow',
        description: 'Wire proposal submission and milestone actions cleanly.',
        category: 'Mobile App',
        budgetMinMinor: 400000,
        budgetMaxMinor: 800000,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          freelanceServiceProvider.overrideWith((ref) => service),
        ],
        child: const MaterialApp(
          home: CampusFreelanceScreen(),
        ),
      ),
    );

    await tester.tap(find.text('Marketplace (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Flutter Escrow Flow'), findsOneWidget);
    expect(find.text('Apply'), findsOneWidget);
  });
}
