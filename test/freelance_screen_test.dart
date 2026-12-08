import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_mobile/features/admin/data/services/admin_service.dart';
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

    await tester.pumpAndSettle();

    expect(find.text('Freelancer Workspace'), findsAtLeastNWidgets(1));
    expect(find.text('Available balance'), findsOneWidget);
    expect(find.textContaining('Browse Jobs'), findsAtLeastNWidgets(1));
    expect(find.text('Active Contracts'), findsAtLeastNWidgets(1));
    expect(find.text('Earnings Overview'), findsAtLeastNWidgets(1));
    await tester.ensureVisible(find.text('Campus Bus Tracker UI'));
    expect(find.text('Campus Bus Tracker UI'), findsOneWidget);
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

    await tester.pumpAndSettle();

    await tester.tap(find.text('Explore Marketplace →'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Flutter Escrow Flow'));
    expect(find.text('Flutter Escrow Flow'), findsOneWidget);
    expect(find.text('Apply'), findsOneWidget);
  });

  test('Enriched Northstar contract, talent, proposal and analytics models parse API JSON', () {
    final contract = EscrowContractModel.fromApiContract({
      'id': 'ctr-rich-1',
      'title': 'Production Payment Gateway',
      'contractType': 'MILESTONE',
      'agreedPriceMinor': 1200000,
      'status': 'ACTIVE',
      'client': {'fullName': 'Priya Nair'},
      'freelancer': {'fullName': 'Rohan Verma'},
      'chatChannelId': 'chan-escrow-99',
      'milestones': [
        {
          'id': 'ms-1',
          'title': 'Webhook Signature Validation',
          'amountMinor': 600000,
          'status': 'FUNDED',
        },
      ],
      'tasks': [
        {
          'id': 'task-1',
          'title': 'Implement HMAC SHA-256 guard',
          'status': 'IN_PROGRESS',
        },
      ],
      'timeEntries': [
        {
          'id': 'te-1',
          'durationMinutes': 90,
          'note': 'Verified Razorpay route idempotency tests',
        },
      ],
      'disputes': [
        {'id': 'dsp-1', 'reason': 'Scope check', 'status': 'OPEN'},
      ],
      'reviews': [
        {'id': 'rev-1', 'rating': 5, 'comment': 'Fast delivery'},
      ],
    });

    expect(contract.freelancerName, 'Rohan Verma');
    expect(contract.chatChannelId, 'chan-escrow-99');
    expect(contract.tasks.single.status, 'IN_PROGRESS');
    expect(contract.timeEntries.single.durationMinutes, 90);
    expect(contract.disputes.length, 1);
    expect(contract.reviews.length, 1);

    final proposal = MarketplaceProposalModel.fromJson({
      'id': 'prop-1',
      'bidAmountMinor': 900000,
      'deliveryDays': 5,
      'status': 'SHORTLISTED',
      'coverLetter': 'Delivered 3 Razorpay Route escrow microservices.',
      'job': {'title': 'Payment Microservice'},
      'freelancer': {'fullName': 'Ananya Singh'},
      'match': {
        'score': 94,
        'breakdown': {'skillsScore': 40, 'experienceScore': 24},
      },
    });
    expect(proposal.applicantName, 'Ananya Singh');
    expect(proposal.matchScore, 94);
    expect(proposal.matchBreakdown['skillsScore'], 40);

    final talent = PublicTalentModel.fromJson({
      'id': 'tp-1',
      'userId': 'u-9',
      'headline': 'Staff Flutter & NestJS Architect',
      'hourlyRateMinor': 250000,
      'skills': ['Flutter', 'NestJS'],
      'completedJobs': 12,
      'averageRating': 4.9,
      'user': {
        'fullName': 'Dev Sharma',
        'username': 'devsharma',
        'university': {'name': 'IIIT Naya Raipur'},
      },
    });
    expect(talent.fullName, 'Dev Sharma');
    expect(talent.hourlyRupees, 2500);
    expect(talent.universityName, 'IIIT Naya Raipur');

    final analytics = RoleAnalyticsModel.fromJson({
      'client': {'jobsPosted': 3, 'totalSpentMinor': 850000},
      'freelancer': {'proposalsSent': 7, 'winRatePct': 42, 'totalEarnedMinor': 1500000},
    });
    expect(analytics.jobsPosted, 3);
    expect(analytics.winRatePct, 42);
    expect(analytics.totalEarnedMinor, 1500000);
  });

  FreelanceService buildSeededNorthstarService() {
    final service = FreelanceService(dio: Dio(), autoInit: false);
    service.gigs = const [
      CampusGigModel(
        id: 'gig-ns-1',
        title: 'AI Timetable Optimizer',
        description: 'Build constraint solver UI for semester courses.',
        budget: 4500,
        category: 'Fullstack',
        clientName: 'Academic Senate',
        proposalCount: 2,
      ),
    ];
    service.contracts = const [
      EscrowContractModel(
        id: 'ctr-ns-1',
        title: 'Escrow Ledger Engine',
        clientName: 'Northstar Labs',
        freelancerName: 'Rohan',
        category: 'Fullstack',
        description: 'Multi-milestone payment escrow and chat room integration.',
        totalAmount: 15000,
        chatChannelId: 'chan-ns-1',
        milestones: [
          EscrowMilestoneModel(
            id: 'ms-ns-1',
            title: 'Architecture & Ledger Migration',
            amount: 15000,
            status: 'FUNDED',
          ),
        ],
        tasks: [
          ContractTaskModel(
            id: 't-1',
            title: 'Implement double-entry journal invariant',
            status: 'TODO',
          ),
        ],
        timeEntries: [
          ContractTimeEntryModel(
            id: 'te-1',
            durationMinutes: 45,
            note: 'Added advisory lock guard',
          ),
        ],
      ),
    ];
    service.marketplaceJobs = const [
      MarketplaceJobModel(
        id: 'job-ns-1',
        title: 'Realtime LiveKit Canvas Bridge',
        description: 'Build Flutter desktop audio/video huddle bridge.',
        category: 'Mobile App',
        budgetMinMinor: 600000,
        budgetMaxMinor: 1200000,
        requiredSkills: ['Flutter', 'WebRTC'],
        matchScore: 91,
      ),
    ];
    service.myJobs = service.marketplaceJobs;
    service.publicTalent = const [
      PublicTalentModel(
        id: 'tal-1',
        userId: 'u-tal-1',
        fullName: 'Meera Krishnan',
        username: 'meera',
        headline: 'Fullstack Escrow & Flutter Engineer',
        hourlyRateMinor: 180000,
        skills: ['Flutter', 'NestJS'],
        averageRating: 4.8,
        completedJobs: 9,
      ),
    ];
    service.organizations = const [
      {
        'id': 'org-1',
        'name': 'Northstar Collective',
        'members': [
          {'id': 'm1', 'role': 'OWNER'},
        ],
      },
    ];
    service.payments = const [
      {'id': 'pay-1', 'provider': 'RAZORPAY_ROUTE', 'status': 'CAPTURED', 'amountMinor': 1500000},
    ];
    service.invoices = const [
      {'id': 'inv-1', 'invoiceNumber': 'INV-2026-001', 'taxAmountMinor': 270000, 'totalAmountMinor': 1500000},
    ];
    service.analytics = const RoleAnalyticsModel(
      jobsPosted: 1,
      proposalsSent: 4,
      winRatePct: 50,
      totalEarnedMinor: 1500000,
      totalSpentMinor: 500000,
    );
    return service;
  }

  testWidgets('Desktop 2-pane workbench and all Northstar role hubs render without overflow at 1440x900', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = buildSeededNorthstarService();
    final adminService = AdminService(dio: Dio(), autoInit: false);
    adminService.marketplaceMetrics = const {'totalGmvMinor': 1500000, 'activeContractsCount': 1};
    adminService.adminDisputes = const [
      {'id': 'dsp-9', 'reason': 'Clarify deliverable scope', 'status': 'OPEN'},
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          freelanceServiceProvider.overrideWith((ref) => service),
          adminServiceProvider.overrideWith((ref) => adminService),
        ],
        child: const MaterialApp(
          home: CampusFreelanceScreen(isAdminCapable: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Workspace role'), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('FIND WORK'), findsOneWidget);
    expect(find.text('SELLER STUDIO'), findsOneWidget);
    expect(find.text('FINANCIAL CENTRE'), findsOneWidget);
    expect(find.text('Admin'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);

    // Desktop Active Contracts 2-pane contract room
    await tester.ensureVisible(find.text('Active Contracts').first);
    await tester.tap(find.text('Active Contracts').first);
    await tester.pumpAndSettle();
    expect(find.text('Architecture & Ledger Migration'), findsOneWidget);
    expect(find.text('Open Contract Chat'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch through Client Hiring Console, Find Freelancers, Agency Studio, Profile, Financial Centre & Admin
    await tester.ensureVisible(find.text('Client').first);
    await tester.tap(find.text('Client').first);
    await tester.pumpAndSettle();
    expect(find.text('HIRE TALENT'), findsOneWidget);
    expect(find.text('Client Company Profile'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Find Freelancers'));
    await tester.tap(find.text('Find Freelancers'));
    await tester.pumpAndSettle();
    expect(find.text('Meera Krishnan'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Agency').first);
    await tester.tap(find.text('Agency').first);
    await tester.pumpAndSettle();
    expect(find.text('Northstar Collective'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Freelancer').first);
    await tester.tap(find.text('Freelancer').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('My Profile & Skills'));
    await tester.tap(find.text('My Profile & Skills'));
    await tester.pumpAndSettle();
    expect(find.text('Save Specialist Profile'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Earnings Overview'));
    await tester.tap(find.text('Earnings Overview'));
    await tester.pumpAndSettle();
    expect(find.text('Earnings & 90/10 Commission Breakdown'), findsOneWidget);
    await tester.tap(find.text('Transactions & GST (1)'));
    await tester.pumpAndSettle();
    expect(find.text('INV-2026-001 · Tax ₹2700'), findsOneWidget);
    await tester.tap(find.text('Payouts & Withdraw'));
    await tester.pumpAndSettle();
    expect(find.text('Payout Accounts & Bank / UPI Withdrawals'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Admin').last);
    await tester.tap(find.text('Admin').last);
    await tester.pumpAndSettle();
    expect(find.text('Overview & Health'), findsOneWidget);
    expect(find.text('Marketplace & Escrow (1)'), findsOneWidget);
    await tester.tap(find.text('Marketplace & Escrow (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Northstar Marketplace Governance'), findsOneWidget);
    await tester.ensureVisible(find.textContaining('Clarify deliverable scope'));
    expect(find.textContaining('Clarify deliverable scope'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile Northstar hub and bottom-sheet Contract Room render without overflow at 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = buildSeededNorthstarService();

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
    await tester.pumpAndSettle();

    expect(find.text('Freelancer Workspace'), findsAtLeastNWidgets(1));
    await tester.ensureVisible(find.text('AI Timetable Optimizer'));
    expect(find.text('AI Timetable Optimizer'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Explore Marketplace →'));
    await tester.tap(find.text('Explore Marketplace →'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Realtime LiveKit Canvas Bridge'));
    expect(find.text('Realtime LiveKit Canvas Bridge'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Manage Work →').first);
    await tester.tap(find.text('Manage Work →').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Active Contracts').first);
    await tester.tap(find.text('Active Contracts').first);
    await tester.pumpAndSettle();
    expect(find.text('Escrow Ledger Engine'), findsOneWidget);
    await tester.ensureVisible(find.text('Escrow Ledger Engine'));
    await tester.tap(find.text('Escrow Ledger Engine'));
    await tester.pumpAndSettle();
    expect(find.text('Open Contract Chat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
