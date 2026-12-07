import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_mobile/features/academics/data/models/academics_models.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:campus_mobile/features/academics/presentation/screens/campus_academics_screen.dart';

void main() {
  test('AttendanceSubjectModel calculates 75% statutory recovery classes accurately', () {
    const low = AttendanceSubjectModel(
      subject: 'Operating Systems',
      attended: 6,
      totalClasses: 10,
      attendancePct: 60,
    );
    expect(low.isBelowStatutory75, isTrue);
    expect(low.classesNeededFor75, 6);

    const safe = AttendanceSubjectModel(
      subject: 'Data Structures',
      attended: 16,
      totalClasses: 20,
      attendancePct: 80,
    );
    expect(safe.isBelowStatutory75, isFalse);
    expect(safe.classesNeededFor75, 0);
    expect(computeOverallAttendancePct([low, safe]), 73);
  });

  testWidgets('CampusAcademicsScreen renders Orbit context banner, timetable slots, and tabs', (
    tester,
  ) async {
    final service = AcademicsService(dio: Dio(), autoInit: false);
    service.timetable = const [
      TimetableDayModel(
        day: 'Monday',
        isToday: true,
        slots: [
          TimetableSlotModel(
            id: 's1',
            subjectName: 'Computer Networks',
            type: 'Theory',
            startTime: '09:00',
            endTime: '10:00',
            room: 'Room 138',
            faculty: 'Dr. Nair',
          ),
        ],
      ),
    ];
    service.attendance = const [
      AttendanceSubjectModel(
        subject: 'Computer Networks',
        attended: 9,
        totalClasses: 10,
        attendancePct: 90,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          academicsServiceProvider.overrideWith((ref) => service),
        ],
        child: const MaterialApp(
          home: CampusAcademicsScreen(initialTab: 0),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Academics'), findsOneWidget);
    expect(find.text('90%'), findsAtLeastNWidgets(1));
    expect(find.text('Computer Networks'), findsOneWidget);
    expect(find.text('Timetable'), findsAtLeastNWidgets(1));
    expect(find.text('Attendance (1)'), findsAtLeastNWidgets(1));
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Notices'), findsAtLeastNWidgets(1));
  });
}
