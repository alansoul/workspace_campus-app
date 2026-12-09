import 'package:campus_mobile/core/constants/api_endpoints.dart';
import 'package:campus_mobile/features/academics/data/models/academics_models.dart';
import 'package:campus_mobile/features/academics/data/services/academics_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cleanAcademicMessageText decodes HTML entities and strips zero-width fillers', () {
    const raw =
        'AWS Bootcamp&#8199;&#65279;&#847; &amp; &quot;Schedule&quot;&nbsp;<br>Bring ID';
    final cleaned = cleanAcademicMessageText(raw);
    expect(cleaned.contains('&#8199;'), isFalse);
    expect(cleaned.contains('&#65279;'), isFalse);
    expect(cleaned.contains('&#847;'), isFalse);
    expect(cleaned, contains('AWS Bootcamp'));
    expect(cleaned, contains('& "Schedule"'));
    expect(cleaned, contains('Bring ID'));
  });

  test('computeIiitSubjectCredits sums to 22 credits across IIIT Sem-1 courses', () {
    final subjects = [
      ('Programming with C', 'CS101', 4),
      ('Calculus', 'MA101', 4),
      ('Linear Algebra & Matrix Analysis', 'MA102', 4),
      ('Digital Electronics using Verilog', 'EC101', 4),
      ('Internet of Things', 'CS102', 3),
      ('International Language Competency (ILC)', 'HS101', 5),
      ('IT Workshop', 'CS103', 3),
      ('Entrepreneurship', 'HS102', 2),
      ('Music', 'CL101', 4),
      ('Yoga / Sports', 'CL102', 3),
    ];
    final total = subjects.fold<int>(
      0,
      (sum, item) => sum + computeIiitSubjectCredits(item.$1, code: item.$2, weeklyHours: item.$3),
    );
    expect(total, 22);
  });

  test('TimetableDayModel.fromJson strips Lunch slots and computes dynamic isToday', () {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final todayName = weekdays[DateTime.now().weekday - 1];
    final otherName = weekdays[(DateTime.now().weekday) % 7];

    final todayModel = TimetableDayModel.fromJson({
      'day': todayName,
      'isToday': false,
      'slots': [
        {'subjectName': 'Calculus', 'startTime': '09:00', 'endTime': '09:55'},
        {'subjectName': 'Lunch Break', 'startTime': '13:00', 'endTime': '14:00'},
      ],
    });
    final staleDayModel = TimetableDayModel.fromJson({
      'day': otherName,
      'isToday': true,
      'slots': [],
    });

    expect(todayModel.isToday, isTrue);
    expect(todayModel.slots.length, 1);
    expect(staleDayModel.isToday, isFalse);
  });

  test('buildAuthorizedFileUrl routes Cloudinary raw PDFs through backend proxy-file endpoint', () async {
    final service = AcademicsService(dio: Dio(), autoInit: false);
    const rawPdfUrl =
        'https://res.cloudinary.com/ddsqb8zgq/raw/upload/v1796772924/northstar/chat/pdf/sample.pdf';

    final authorizedView = await service.buildAuthorizedFileUrl(rawPdfUrl);
    final authorizedDownload =
        await service.buildAuthorizedFileUrl(rawPdfUrl, forceDownload: true);

    expect(authorizedView, startsWith('${ApiEndpoints.socketUrl}/api/chat/proxy-file?'));
    expect(authorizedView, contains(Uri.encodeQueryComponent(rawPdfUrl)));
    expect(authorizedDownload, contains('download=1'));
  });
}
