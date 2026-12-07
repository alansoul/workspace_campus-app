import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:campus_mobile/core/design_system/orbit_tokens.dart';
import 'package:campus_mobile/features/academics/data/models/academics_models.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/auth/data/auth_repository.dart';
import 'package:campus_mobile/features/auth/data/models/user_model.dart';
import 'package:campus_mobile/features/dashboard/presentation/controllers/shell_nav_provider.dart';
import 'package:campus_mobile/features/dashboard/presentation/screens/dashboard_shell.dart';
import 'package:campus_mobile/features/freelance/data/models/freelance_models.dart';
import 'package:campus_mobile/features/freelance/data/services/freelance_service.dart';
import 'widget_test.dart';

class _QaAuthRepo extends FakeAuthRepository {
  @override
  Future<UserModel?> getProfile() async => UserModel(
        id: 'qa-stu-1',
        email: 'alan@iiitnr.edu.in',
        username: 'alan',
        fullName: 'Alan Turing',
        role: 'STUDENT',
        universityId: 'iiitnr',
        universityName: 'IIIT Naya Raipur',
        branch: 'CSE',
        semester: 5,
        rollNumber: '23100042',
        accountType: 'INSTITUTIONAL',
      );
}

AcademicsService _seededAcademics() {
  final svc = AcademicsService(dio: Dio(), autoInit: false);
  svc.selectedBranch = 'CSE';
  svc.selectedSemester = 5;
  svc.roomNo = 'LH-204';
  svc.timetable = const [
    TimetableDayModel(
      day: 'Monday',
      isToday: true,
      slots: [
        TimetableSlotModel(
          id: 'm1',
          subjectName: 'Operating Systems',
          type: 'Theory',
          startTime: '09:00',
          endTime: '10:00',
          room: 'LH-204',
          faculty: 'Dr. Menon',
        ),
        TimetableSlotModel(
          id: 'm2',
          subjectName: 'Database Systems Lab',
          type: 'Practical',
          startTime: '11:00',
          endTime: '13:00',
          room: 'Lab-3',
          faculty: 'Prof. Iyer',
        ),
      ],
    ),
    TimetableDayModel(
      day: 'Tuesday',
      slots: [
        TimetableSlotModel(
          id: 't1',
          subjectName: 'Computer Networks',
          type: 'Theory',
          startTime: '10:00',
          endTime: '11:00',
          room: 'LH-108',
          faculty: 'Dr. Nair',
        ),
      ],
    ),
  ];
  svc.attendance = const [
    AttendanceSubjectModel(
      subject: 'Operating Systems',
      attended: 18,
      totalClasses: 20,
      attendancePct: 90,
    ),
    AttendanceSubjectModel(
      subject: 'Computer Networks',
      attended: 14,
      totalClasses: 20,
      attendancePct: 70,
    ),
  ];
  svc.assignments = const [
    AssignmentModel(
      id: 'a1',
      title: 'B-Tree Indexing Engine',
      subject: 'Database Systems',
      dueDate: 'Tomorrow',
      priority: 'High',
      status: 'In Progress',
    ),
  ];
  svc.exams = const [
    ExamModel(
      id: 'e1',
      title: 'End-Sem Exam',
      subject: 'Operating Systems',
      dateStr: 'Dec 18 · 10:00 AM',
      room: 'Auditorium A',
    ),
  ];
  svc.notices = const [
    CampusNoticeModel(
      id: 'n1',
      title: 'Practical Viva Dates Released',
      category: 'Exam',
      summary: 'Batch A & B viva schedules updated on the portal.',
      isImportant: true,
      dateStr: 'Today',
    ),
  ];
  return svc;
}

FreelanceService _seededFreelance() {
  final svc = FreelanceService(dio: Dio(), autoInit: false);
  svc.gigs = const [
    CampusGigModel(
      id: 'g1',
      title: 'Flutter Campus Shuttle Live Map',
      description: 'Real-time transit markers & schedule ETA sheet.',
      budget: 6500,
      category: 'Mobile App',
      clientName: 'Student Council',
      proposalCount: 4,
    ),
  ];
  svc.marketplaceJobs = const [
    MarketplaceJobModel(
      id: 'j1',
      title: 'Stripe & Razorpay Escrow Webhook Audit',
      description: 'Harden idempotency keys and double-entry ledger reconciler.',
      category: 'Fullstack',
      budgetMinMinor: 1200000,
      budgetMaxMinor: 2000000,
      requiredSkills: ['NestJS', 'PostgreSQL', 'Stripe'],
      matchScore: 95,
    ),
  ];
  svc.contracts = const [
    EscrowContractModel(
      id: 'c1',
      title: 'Northstar Mobile UI Kit',
      clientName: 'Campus Ventures',
      freelancerName: 'Alan Turing',
      category: 'UI/UX Design',
      description: 'Component library and responsive dashboard screens.',
      totalAmount: 18000,
      milestones: [
        EscrowMilestoneModel(
          id: 'ms1',
          title: 'Design System Tokens',
          amount: 9000,
          status: 'SETTLED',
          isCompleted: true,
        ),
        EscrowMilestoneModel(
          id: 'ms2',
          title: 'Desktop Split Workbench',
          amount: 9000,
          status: 'FUNDED',
          isCompleted: false,
        ),
      ],
    ),
  ];
  svc.financeSummary = const FinanceBalanceSummary(
    availableBalanceMinor: 900000,
    withdrawnTotalMinor: 450000,
    providerAccountCount: 1,
  );
  return svc;
}

Future<void> _captureBoundaryPng(
  WidgetTester tester,
  GlobalKey key,
  String outPath,
) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return;
    final file = File(outPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(byteData.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final captureDir = Platform.environment['ORBIT_QA_SCREENSHOT_DIR'];

  for (final spec in const [
    (name: 'Android 360x800 Light', size: Size(360, 800), dark: false),
    (name: 'Android 390x844 Dark', size: Size(390, 844), dark: true),
    (name: 'Android 430x932 Light', size: Size(430, 932), dark: false),
    (name: 'Windows 1280x800 Light', size: Size(1280, 800), dark: false),
    (name: 'Windows 1366x768 Dark', size: Size(1366, 768), dark: true),
    (name: 'Windows 1440x900 Light', size: Size(1440, 900), dark: false),
    (name: 'Windows 1920x1080 Dark', size: Size(1920, 1080), dark: true),
  ]) {
    testWidgets('Orbit unified shell renders Overview, Academics, Freelance with 0 overflows on ${spec.name}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = spec.size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final captureKey = GlobalKey();
      final academics = _seededAcademics();
      final freelance = _seededFreelance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_QaAuthRepo()),
            academicsServiceProvider.overrideWith((ref) => academics),
            freelanceServiceProvider.overrideWith((ref) => freelance),
          ],
          child: RepaintBoundary(
            key: captureKey,
            child: MaterialApp(
              theme: spec.dark ? OrbitThemeData.dark() : OrbitThemeData.light(),
              home: const DashboardShell(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final shouldCapture = captureDir != null &&
          captureDir.isNotEmpty &&
          (spec.name == 'Android 360x800 Light' ||
              spec.name == 'Android 390x844 Dark' ||
              spec.name == 'Windows 1440x900 Light' ||
              spec.name == 'Windows 1920x1080 Dark');

      if (shouldCapture) {
        final slug = spec.name.replaceAll(' ', '_').toLowerCase();
        await _captureBoundaryPng(
          tester,
          captureKey,
          '$captureDir/${slug}_overview.png',
        );
      }

      // Switch to Academics via NavigationBar (mobile) or Primary Rail (desktop)
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DashboardShell)),
      );
      if (spec.size.width < 900) {
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Academics'),
          ),
        );
      } else {
        await tester.tap(
          find.descendant(
            of: find.byType(Scaffold),
            matching: find.byIcon(Icons.school_outlined),
          ).first,
        );
      }
      await tester.pumpAndSettle();
      expect(find.text('Classes Today'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);

      if (shouldCapture) {
        final slug = spec.name.replaceAll(' ', '_').toLowerCase();
        await _captureBoundaryPng(
          tester,
          captureKey,
          '$captureDir/${slug}_academics.png',
        );
      }

      // Open Timetable tab inside Academics
      final timetableFinder = find.text('Timetable').first;
      await tester.ensureVisible(timetableFinder);
      await tester.pumpAndSettle();
      await tester.tap(timetableFinder);
      await tester.pumpAndSettle();
      expect(find.text('Class Schedule'), findsOneWidget);
      expect(find.textContaining('Operating Systems'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);

      // Switch to Freelance
      container.read(orbitRootDestinationProvider.notifier).state =
          OrbitRootDestination.freelance;
      await tester.pumpAndSettle();
      expect(find.text('Stripe & Razorpay Escrow Webhook Audit'), findsOneWidget);
      expect(tester.takeException(), isNull);

      if (shouldCapture) {
        final slug = spec.name.replaceAll(' ', '_').toLowerCase();
        await _captureBoundaryPng(
          tester,
          captureKey,
          '$captureDir/${slug}_freelance.png',
        );
      }
    });
  }
}
