import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:campus_mobile/features/academics/data/models/academics_models.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/academics/presentation/screens/campus_academics_screen.dart';
import 'package:campus_mobile/features/auth/data/auth_repository.dart';
import 'package:campus_mobile/features/auth/data/models/user_model.dart';
import 'package:campus_mobile/features/dashboard/presentation/screens/dashboard_shell.dart';
import 'package:campus_mobile/features/freelance/data/models/freelance_models.dart';
import 'package:campus_mobile/shared/widgets/pastel_bento_widgets.dart';
import 'widget_test.dart';

class _StudentFakeAuthRepo extends FakeAuthRepository {
  @override
  Future<UserModel?> getProfile() async => UserModel(
        id: 'stu-1',
        email: 'alan@iiitnr.edu.in',
        username: 'alan',
        fullName: 'Alan Turing',
        role: 'STUDENT',
        universityId: 'iiitnr',
        universityName: 'IIIT Naya Raipur',
        branch: 'CSE',
        semester: 3,
        accountType: 'INSTITUTIONAL',
      );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('Extended University and Escrow models parse backend PostgreSQL payloads', () {
    final task = AcademicTaskModel.fromJson({
      'id': 't1',
      'title': 'Finish OS Lab Report',
      'category': 'Practical',
      'dueDate': 'Tomorrow',
      'isCompleted': false,
      'priority': 'HIGH',
    });
    expect(task.priority, 'HIGH');

    final exam = ExamModel.fromJson({
      'id': 'e1',
      'title': 'Mid-Sem DBMS',
      'subject': 'DBMS',
      'type': 'Mid-Sem',
      'dateStr': 'Dec 18',
      'room': 'Hall A',
    });
    expect(exam.room, 'Hall A');

    final complaint = ComplaintModel.fromJson({
      'id': 'c1',
      'title': 'Hostel Wi-Fi router reset',
      'description': 'Floor 3 AP offline',
      'category': 'Hostel',
      'status': 'UNDER_REVIEW',
      'author': {'fullName': 'Rohan'},
    });
    expect(complaint.authorName, 'Rohan');
    expect(complaint.status, 'UNDER_REVIEW');

    final escrow = EscrowContractModel.fromApiContract({
      'id': 'esc-1',
      'amount': 6000,
      'status': 'FUNDS_HELD',
      'gig': {
        'title': 'Campus UI Sprint',
        'category': 'UI/UX Design',
        'description': 'Mobile onboarding pastel cards',
        'client': {'fullName': 'Tech Club'},
      },
    });
    expect(escrow.isBackedByDb, isTrue);
    expect(escrow.totalAmount, 6000);
    expect(escrow.completedMilestones, 1);
  });

  testWidgets('Mobile Pastel Bento Dashboard renders Progress Ring, Pulse Chart, 2x2 Grid & Floating Dock cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final academics = AcademicsService(dio: Dio(), autoInit: false);
    academics.attendance = const [
      AttendanceSubjectModel(
        subject: 'Computer Networks',
        attended: 9,
        totalClasses: 10,
        attendancePct: 90,
      ),
    ];
    academics.tasks = const [
      AcademicTaskModel(id: 't1', title: 'Revise COA Units'),
    ];
    academics.exams = const [
      ExamModel(id: 'ex1', title: 'Mid-Sem COA', subject: 'COA', dateStr: 'Dec 20'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_StudentFakeAuthRepo()),
          academicsServiceProvider.overrideWith((ref) => academics),
        ],
        child: const MaterialApp(home: DashboardShell()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hello, Alan'), findsOneWidget);
    expect(find.text('Your Progress'), findsOneWidget);
    expect(find.byType(RadialProgressRing), findsOneWidget);
    expect(find.byType(HatchedBarChart), findsOneWidget);
    expect(find.byType(FloatingPastelDock), findsOneWidget);
    expect(find.byTooltip('Quick Create'), findsOneWidget);
    expect(find.bySemanticsLabel('Circle'), findsOneWidget);
    expect(find.text('Campus Academics'), findsOneWidget);
    expect(find.text('Tasks & Due'), findsOneWidget);
    expect(find.text('Exams & PYQs'), findsOneWidget);
    expect(find.text('Events & Desk'), findsOneWidget);

    await tester.tap(find.byTooltip('Quick Create'));
    await tester.pumpAndSettle();
    expect(find.text('Create & Sync'), findsOneWidget);
    expect(find.text('Open Campus Chat & Calls'), findsOneWidget);
  });

  testWidgets('CampusAcademicsScreen switches smoothly across extended PostgreSQL hub views',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = AcademicsService(dio: Dio(), autoInit: false);
    service.tasks = const [
      AcademicTaskModel(id: 't1', title: 'Submit OS Lab Record'),
    ];
    service.assignments = const [
      AssignmentModel(id: 'a1', title: 'ER Diagram Project', subject: 'DBMS'),
    ];
    service.events = const [
      CampusEventModel(
        id: 'ev1',
        title: 'Hack-a-Sol 2026',
        description: '24h Campus Hackathon',
        dateTimeStr: 'Sat 10 AM',
        venue: 'Auditorium',
        registeredCount: 42,
      ),
    ];
    service.complaints = const [
      ComplaintModel(
        id: 'cmp1',
        title: 'Water cooler filter',
        description: 'Needs service on Block B',
        category: 'Hostel',
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          academicsServiceProvider.overrideWith((ref) => service),
        ],
        child: const MaterialApp(
          home: CampusAcademicsScreen(initialTab: 3),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Personal Student Planner'), findsOneWidget);
    expect(find.text('Submit OS Lab Record'), findsOneWidget);

    await tester.ensureVisible(find.text('Events (1)'));
    await tester.tap(find.text('Events (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Hack-a-Sol 2026'), findsOneWidget);

    await tester.ensureVisible(find.text('Campus Desk'));
    await tester.tap(find.text('Campus Desk'));
    await tester.pumpAndSettle();
    expect(find.text('Campus Directory & Help Desk'), findsOneWidget);
  });
}
