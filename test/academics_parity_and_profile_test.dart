import 'dart:typed_data';
import 'package:campus_mobile/core/utils/device_file_picker_helper.dart';
import 'package:campus_mobile/features/academics/data/models/academics_models.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/academics/presentation/screens/campus_academics_screen.dart';
import 'package:campus_mobile/features/academics/presentation/widgets/academic_calendar_and_exams_widgets.dart';
import 'package:campus_mobile/features/academics/presentation/widgets/academic_whatsapp_and_lostfound_widgets.dart';
import 'package:campus_mobile/features/academics/presentation/widgets/academics_dialogs.dart';
import 'package:campus_mobile/features/academics/presentation/widgets/academics_sidebar_sections.dart';
import 'package:campus_mobile/features/academics/presentation/widgets/student_profile_full_view.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

AcademicsService _buildTestService() {
  final service = AcademicsService(dio: Dio(), autoInit: false);
  service.expectedDomains = const ['university.edu'];
  service.gmailConnected = true;
  service.gmailEmail = 'student@university.edu';
  service.driveConnected = true;
  service.driveEmail = 'student@university.edu';
  service.assignments = const [
    AssignmentModel(
      id: 'a1',
      title: 'Compiler Design Lab 2',
      subject: 'Compilers',
      dueDate: '2026-12-18',
      attachmentUrl: '/api/chat/files/lab2.pdf',
    ),
  ];
  service.practicals = const [
    PracticalModel(
      id: 'p1',
      title: 'Socket Programming Lab',
      subject: 'Networks',
      labName: 'Lab 2',
      dueInDaysText: 'Tomorrow',
    ),
  ];
  service.exams = const [
    ExamModel(
      id: 'e1',
      title: 'End-Sem Operating Systems',
      subject: 'Operating Systems',
      dateStr: '2026-12-22',
      timeStr: '10:00 AM',
      room: 'Exam Hall A',
      syllabus: 'Chapters 1-6',
      seatInfo: 'B-14',
      attachmentUrl: '/api/chat/files/os-datesheet.pdf',
      attachmentName: 'os-datesheet.pdf',
    ),
  ];
  service.tasks = const [
    AcademicTaskModel(id: 't1', title: 'Revise Unit 3'),
  ];
  service.notices = const [
    CampusNoticeModel(
      id: 'n1',
      title: 'Winter Exam Datesheet Released',
      summary: 'Downloaded from registrar circular.',
      attachmentUrl: '/api/chat/files/datesheet.pdf',
      attachmentName: 'datesheet.pdf',
    ),
  ];
  service.events = const [
    CampusEventModel(
      id: 'ev1',
      title: 'Northstar Hackathon 2026',
      description: 'Annual campus hackathon and demo day.',
      dateTimeStr: '2026-12-20 09:00',
      venue: 'Main Auditorium',
      category: 'Hackathon',
    ),
  ];
  service.lostItems = const [
    LostFoundModel(
      id: 'lf1',
      title: 'Black Dell Latitude Bag',
      location: 'Academic Block A',
      status: 'Found',
      category: 'Bag',
      reporterName: 'Rohan Singh',
      reporterContact: 'rohan@university.edu',
      reporterDetails: 'CSE Sem 3 · Hostel B2',
    ),
  ];
  service.studentProfile = const StudentProfileFullModel(
    userId: 'stu-1',
    fullName: 'Alan Soul',
    headline: 'CS Senior & Systems Builder',
    branch: 'CSE',
    semester: 5,
    enrollmentNumber: '21CSE1042',
    verificationStatus: 'APPROVED',
    completenessScore: 88,
    socialLinksJson: {'github': 'https://github.com/alansoul'},
  );
  return service;
}

void main() {
  testWidgets(
    'Desktop sidebar renders exact 3 groups and 15 items + real empty attendance state',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = _buildTestService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            academicsServiceProvider.overrideWith((ref) => service),
          ],
          child: const MaterialApp(
            home: CampusAcademicsScreen(initialTab: 9),
          ),
        ),
      );

      expect(find.text('CORE WORKSPACE'), findsOneWidget);
      expect(find.text('COURSEWORK & EXAMS'), findsOneWidget);
      expect(find.text('CAMPUS & IDENTITY'), findsOneWidget);

      for (final label in [
        'Dashboard',
        'Timetable',
        'Calendar',
        'Subjects',
        'Lecture Drive',
        'Assignments (1)',
        'Practicals (1)',
        'Exams (1)',
        'Attendance (0)',
        'Tasks (1)',
        'Notices (1)',
        'Events (1)',
        'Resources',
        'MCP & Plugins',
        'Info & Profile',
      ]) {
        expect(find.text(label), findsWidgets);
      }

      expect(find.text('No logs yet'), findsOneWidget);
    },
  );

  testWidgets(
    'AcademicMcpSyncView renders strictly Gmail, Google Drive, GitHub Education and domain lock',
    (tester) async {
      final service = _buildTestService();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AcademicMcpSyncView(service: service),
            ),
          ),
        ),
      );

      expect(find.text('Gmail Campus Sync'), findsOneWidget);
      expect(find.text('Google Drive Academic Sync'), findsOneWidget);
      expect(find.text('GitHub Education & Portfolio'), findsOneWidget);
      expect(find.text('Institutional Domain Match: @university.edu'), findsOneWidget);

      expect(find.textContaining('Outlook'), findsNothing);
      expect(find.textContaining('Moodle'), findsNothing);
      expect(find.textContaining('Zimbra'), findsNothing);
    },
  );

  testWidgets(
    'AcademicCalendarBoard and RichExamsBoard render current year, countdown, and PDF actions',
    (tester) async {
      final service = _buildTestService();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  AcademicCalendarBoard(service: service),
                  RichExamsBoard(service: service, initialMode: 0),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('${DateTime.now().year}'), findsWidgets);
      expect(find.text('Examinations Hub'), findsOneWidget);
      expect(find.text('NEXT EXAM'), findsOneWidget);
      expect(find.text('os-datesheet.pdf'), findsWidgets);
    },
  );

  testWidgets(
    'EnhancedLostFoundBoard supports status filtering and reporter details',
    (tester) async {
      final service = _buildTestService();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: EnhancedLostFoundBoard(
                service: service,
                defaultReporterName: 'Alan Soul',
              ),
            ),
          ),
        ),
      );

      expect(find.text('Black Dell Latitude Bag'), findsOneWidget);
      expect(find.textContaining('Rohan Singh'), findsOneWidget);

      await tester.tap(find.text('Lost'));
      await tester.pumpAndSettle();
      expect(find.text('Black Dell Latitude Bag'), findsNothing);
      expect(find.text('No lost or found reports match filters.'), findsOneWidget);
    },
  );

  testWidgets(
    'StudentProfileFullView renders all 10 sections and scrubs sensitive info in Public Preview',
    (tester) async {
      final service = _buildTestService();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StudentProfileFullView(service: service),
            ),
          ),
        ),
      );
      await tester.pump();

      for (final label in [
        'Personal',
        'Academics',
        'ID Verify',
        'Skills',
        'Portfolio',
        'Experience',
        'Awards',
        'Socials',
        'Career',
        'Privacy',
      ]) {
        expect(find.text(label), findsOneWidget);
      }

      expect(find.textContaining('21CSE1042'), findsOneWidget);

      await tester.tap(find.text('Public Preview'));
      await tester.pump();

      expect(find.textContaining('21CSE1042'), findsNothing);
      expect(find.text('Privacy'), findsNothing);
    },
  );

  testWidgets(
    'TimetableDayModel caps Monday periods at 8 and profile Edit mode exposes full Experience/Awards CRUD',
    (tester) async {
      final parsedDay = TimetableDayModel.fromJson({
        'day': 'Monday',
        'slots': List.generate(
          10,
          (i) => {
            'id': 's-$i',
            'subjectName': i == 1 ? 'Calculus' : 'Course $i',
            'startTime': i == 1 ? '09:00' : '${(9 + i).toString().padLeft(2, '0')}:00',
            'endTime': '${(9 + i).toString().padLeft(2, '0')}:55',
          },
        )..[0]['subjectName'] = 'Calculus',
      });
      expect(parsedDay.slots.length, 8);

      final service = _buildTestService();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StudentProfileFullView(service: service),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Edit Info'));
      await tester.pump();
      await tester.tap(find.text('Experience'));
      await tester.pump();
      expect(find.text('Add Experience'), findsOneWidget);

      await tester.tap(find.text('Awards'));
      await tester.pump();
      expect(find.text('Add Achievement'), findsOneWidget);

      await tester.tap(find.text('Career'));
      await tester.pump();
      expect(find.text('Career Availability'), findsOneWidget);
      expect(find.text('Add Interest'), findsOneWidget);
    },
  );

  testWidgets(
    'showCreateNoteDialog supports device file upload button and showCreatePracticalDialog shows Due Date picker',
    (tester) async {
      final service = _buildTestService();
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Column(
                children: [
                  ElevatedButton(
                    onPressed: () => showCreateNoteDialog(ctx, service),
                    child: const Text('Open Note Dialog'),
                  ),
                  ElevatedButton(
                    onPressed: () => showCreatePracticalDialog(ctx, service),
                    child: const Text('Open Practical Dialog'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Note Dialog'));
      await tester.pumpAndSettle();
      expect(find.text('Choose File from Device (PDF/PPT/Image)'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Practical Dialog'));
      await tester.pumpAndSettle();
      expect(find.text('Submission Due Date'), findsOneWidget);
    },
  );

  testWidgets(
    'StudentProfileFullView Change DP and Banner buttons upload images with inferred mimeType and persist to backend',
    (tester) async {
      final uploadedRequests = <Map<String, dynamic>>[];
      final patchedPayloads = <Map<String, dynamic>>[];
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path.contains('/university/student-profile/me') &&
                options.method == 'GET') {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'id': 'sp-1',
                    'userId': 'u-1',
                    'fullName': 'Alan Soul',
                    'branch': 'CSE',
                    'semester': 1,
                    'enrollmentNumber': '21CSE1042',
                    'completenessScore': 60,
                  },
                ),
              );
            }
            if (options.path.contains('/university/assets/upload') &&
                options.method == 'POST') {
              final body = Map<String, dynamic>.from(options.data as Map);
              uploadedRequests.add(body);
              final kind = body['kind'];
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 201,
                  data: {
                    'fileUrl': kind == 'student_avatar'
                        ? 'https://res.cloudinary.com/demo/image/upload/v1/northstar/profiles/avatars/dp.jpg'
                        : 'https://res.cloudinary.com/demo/image/upload/v1/northstar/profiles/banners/banner.webp',
                    'fileName': body['fileName'],
                  },
                ),
              );
            }
            if (options.path.contains('/university/student-profile/me') &&
                options.method == 'PATCH') {
              final body = Map<String, dynamic>.from(options.data as Map);
              patchedPayloads.add(body);
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'id': 'sp-1',
                    'userId': 'u-1',
                    'fullName': 'Alan Soul',
                    'branch': 'CSE',
                    'semester': 1,
                    'avatarUrl': body['avatarUrl'],
                    'coverBannerUrl': body['coverBannerUrl'],
                    'completenessScore': 65,
                  },
                ),
              );
            }
            return handler.next(options);
          },
        ),
      );

      final service = AcademicsService(dio: dio, autoInit: false);
      service.studentProfile = _buildTestService().studentProfile;
      String? syncedAvatarUrl;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StudentProfileFullView(
                service: service,
                onAvatarSynced: (url) => syncedAvatarUrl = url,
                customFilePicker: (kind, pdfOnly) async => PickedDeviceFile(
                  name: kind == 'student_avatar' ? 'photo.jpg' : 'cover.webp',
                  bytes: Uint8List.fromList([1, 2, 3, 4]),
                  sizeBytes: 4,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Change DP'));
      await tester.pumpAndSettle();

      expect(uploadedRequests.length, 1);
      expect(uploadedRequests.first['kind'], 'student_avatar');
      expect(uploadedRequests.first['mimeType'], 'image/jpeg');
      expect(
        patchedPayloads.any(
          (p) =>
              p['avatarUrl'] ==
              'https://res.cloudinary.com/demo/image/upload/v1/northstar/profiles/avatars/dp.jpg',
        ),
        isTrue,
      );
      expect(
        syncedAvatarUrl,
        'https://res.cloudinary.com/demo/image/upload/v1/northstar/profiles/avatars/dp.jpg',
      );
      expect(find.text('Display picture updated.'), findsOneWidget);
      ScaffoldMessenger.of(tester.element(find.text('Banner'))).clearSnackBars();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Banner'));
      await tester.pumpAndSettle();

      expect(uploadedRequests.length, 2);
      expect(uploadedRequests.last['kind'], 'student_banner');
      expect(uploadedRequests.last['mimeType'], 'image/webp');
      expect(
        patchedPayloads.any(
          (p) =>
              p['coverBannerUrl'] ==
              'https://res.cloudinary.com/demo/image/upload/v1/northstar/profiles/banners/banner.webp',
        ),
        isTrue,
      );
      expect(find.text('Profile banner updated.'), findsOneWidget);
    },
  );
}
