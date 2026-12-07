import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/admin/data/services/admin_service.dart';
import 'package:campus_mobile/features/admin/presentation/views/admin_console_view.dart';
import 'package:campus_mobile/features/auth/data/models/user_model.dart';
import 'package:campus_mobile/features/freelance/data/services/freelance_service.dart';
import 'package:campus_mobile/features/freelance/presentation/screens/campus_freelance_screen.dart';

void main() {
  test('UserModel and AdminService recognize all 5 governance roles accurately', () {
    for (final role in [
      'ADMIN',
      'CAMPUS_ADMIN',
      'SUPER_ADMIN',
      'FINANCE_OPERATOR',
      'SUPPORT_OPERATOR',
    ]) {
      final user = UserModel.fromJson({
        'id': 'u-$role',
        'fullName': 'Staff $role',
        'email': '$role@campus.edu',
        'role': role,
      });
      expect(user.isAdminCapable, isTrue, reason: 'Failed for $role');
      expect(AdminService.hasAdminRole(user.role), isTrue);
    }

    final student = UserModel.fromJson({
      'id': 'u-stu',
      'fullName': 'Regular Student',
      'email': 'student@campus.edu',
      'role': 'STUDENT',
    });
    expect(student.isAdminCapable, isFalse);
    expect(AdminService.canAdjudicateFinance('FINANCE_OPERATOR'), isTrue);
    expect(AdminService.canAdjudicateFinance('SUPPORT_OPERATOR'), isFalse);
    expect(AdminService.canManageStaff('SUPER_ADMIN'), isTrue);
    expect(AdminService.isCampusScoped('CAMPUS_ADMIN'), isTrue);
  });

  testWidgets('Agency switch with 0 orgs navigates smoothly without alarming error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = FreelanceService(dio: Dio(), autoInit: false)
      ..activeWorkspaceMode = 'FREELANCER'
      ..organizations = const [];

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

    await tester.tap(find.text('Agency'));
    await tester.pumpAndSettle();

    expect(
      find.text('Create your first Agency organization to activate Agency mode.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Wallet isolates Freelancer Earnings vs Client Spend by active mode and user ID', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final user = UserModel.fromJson({
      'id': 'user-1',
      'fullName': 'Rohan',
      'email': 'rohan@iiitnr.edu.in',
      'role': 'STUDENT',
    });

    final service = FreelanceService(dio: Dio(), autoInit: false)
      ..activeWorkspaceMode = 'FREELANCER'
      ..invoices = [
        {
          'id': 'inv-freelance',
          'invoiceNumber': 'INV-FREE-1',
          'totalAmountMinor': 400000,
          'platformFeeMinor': 40000,
          'contract': {'freelancerId': 'user-1', 'clientId': 'other-client'},
        },
        {
          'id': 'inv-client',
          'invoiceNumber': 'INV-CLIENT-1',
          'totalAmountMinor': 900000,
          'platformFeeMinor': 90000,
          'contract': {'freelancerId': 'other-freelancer', 'clientId': 'user-1'},
        },
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          freelanceServiceProvider.overrideWith((ref) => service),
        ],
        child: MaterialApp(
          home: CampusFreelanceScreen(user: user),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Earnings Overview'));
    await tester.tap(find.text('Earnings Overview'));
    await tester.pumpAndSettle();

    expect(find.text('Gross Settled: ₹4000'), findsOneWidget);
    expect(find.textContaining('FREELANCER EARNINGS & PAYOUTS'), findsOneWidget);

    service.activeWorkspaceMode = 'CLIENT';
    service.notifyListeners();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Billing & Invoices').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Earnings & 10% Split'));
    await tester.pumpAndSettle();

    expect(find.text('Gross Settled: ₹9000'), findsOneWidget);
    expect(find.textContaining('CLIENT BILLING & ESCROW SPEND'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AdminConsoleView renders full Control Centre at 1440x900 and fires Back to Dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var backPressed = false;
    final admin = AdminService(dio: Dio(), autoInit: false)
      ..universityName = 'IIIT Naya Raipur'
      ..domains = const ['iiitnr.edu.in']
      ..controlMetrics = {
        'totalUsers': 120,
        'activeUsers': 84,
        'verifiedStudents': 95,
        'freelancers': 40,
        'clients': 20,
        'agencies': 3,
        'publishedJobs': 18,
        'publishedServices': 12,
        'activeContracts': 7,
        'openDisputes': 1,
        'reportedContent': 2,
      }
      ..controlFinancial = {
        'grossVolumeMinor': 5000000,
        'platformRevenueMinor': 500000,
        'escrowLiabilityMinor': 1200000,
        'settledPayoutsMinor': 3300000,
        'pendingPayoutObligationMinor': 200000,
      }
      ..systemHealth = {
        'overall': 'HEALTHY',
        'checks': [
          {'name': 'PostgreSQL', 'status': 'UP', 'detail': '8 ms'},
          {'name': 'Redis Queue', 'status': 'UP', 'detail': '2 ms'},
        ],
      }
      ..controlUsers = [
        {
          'id': 'u-1',
          'fullName': 'Ananya Verma',
          'email': 'ananya@iiitnr.edu.in',
          'role': 'STUDENT',
          'status': 'ACTIVE',
        },
      ]
      ..controlUsersTotal = 1
      ..supportTickets = [
        {
          'id': 't-1',
          'subject': 'Verify UPI payout bank account',
          'description': 'Waiting for KYC confirmation.',
          'status': 'OPEN',
          'priority': 'HIGH',
        },
      ]
      ..platformSettings = [
        {
          'key': 'feature.services_marketplace',
          'category': 'FEATURE_FLAG',
          'valueJson': {'enabled': true},
        },
      ];

    final academics = AcademicsService(dio: Dio(), autoInit: false);
    final superAdmin = UserModel.fromJson({
      'id': 'sa-1',
      'fullName': 'Root Admin',
      'email': 'root@iiitnr.edu.in',
      'role': 'SUPER_ADMIN',
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminServiceProvider.overrideWith((ref) => admin),
          academicsServiceProvider.overrideWith((ref) => academics),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AdminConsoleView(
              user: superAdmin,
              onBackToDashboard: () => backPressed = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('← Dashboard').first);
    await tester.pumpAndSettle();
    expect(backPressed, isTrue);

    await tester.tap(find.text('Overview & Health'));
    await tester.pumpAndSettle();
    expect(find.text('Platform Telemetry & Governance Overview'), findsOneWidget);
    expect(find.text('System Health Matrix'), findsOneWidget);
    expect(find.text('PostgreSQL'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('People & Orgs'));
    await tester.pumpAndSettle();
    expect(find.text('Ananya Verma'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Marketplace & Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Tickets & Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Verify UPI payout bank account'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Security & Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Settings & Flags'));
    await tester.pumpAndSettle();
    expect(find.text('feature.services_marketplace'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
