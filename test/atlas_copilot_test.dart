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
import 'package:campus_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:campus_mobile/features/copilot/data/models/atlas_animations.dart';
import 'package:campus_mobile/features/copilot/data/models/mochi_settings.dart';
import 'package:campus_mobile/features/copilot/presentation/screens/atlas_copilot_screen.dart';
import 'package:campus_mobile/features/copilot/presentation/widgets/atlas_avatar_widget.dart';
import 'package:campus_mobile/features/copilot/presentation/widgets/atlas_markdown_view.dart';
import 'widget_test.dart';

class _StudentTestAuthRepo extends FakeAuthRepository {
  @override
  Future<UserModel?> getProfile() async => UserModel(
        id: 'stu-42',
        email: 'rohan@iiitnr.edu.in',
        username: 'alansoul',
        fullName: 'Rohan Singh',
        role: 'STUDENT',
        universityId: 'iiitnr',
        universityName: 'IIIT Naya Raipur',
        branch: 'CSE',
        semester: 4,
        rollNumber: '231010042',
        cgpa: 9.1,
        section: 'A',
        accountType: 'INSTITUTIONAL',
        skills: const ['Flutter', 'NestJS', 'Three.js'],
      );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('Atlas animation registry provides 56+ unique valid acts across 6 categories', () {
    expect(kAtlasAnimations.length, greaterThanOrEqualTo(56));
    final ids = kAtlasAnimations.map((a) => a.id).toSet();
    expect(ids.length, kAtlasAnimations.length);

    for (final act in kAtlasAnimations) {
      expect(kAtlasAnimationCategories.contains(act.category), isTrue);
      expect(act.durationSec, greaterThan(0));
      final sample = act.evaluate(act.durationSec * 0.5, 0.5);
      expect(sample.sx.isFinite, isTrue);
      expect(sample.sy.isFinite, isTrue);
    }

    expect(resolveAtlasAct('wave_bounce')?.id, 'wave_bounce');
    expect(resolveAtlasAct('celebrate_twirl')?.id, 'rainbow_aura_twirl');
    expect(resolveAtlasAct('idle'), isNull);
  });

  test('Atlas prompt matcher avoids false substring matches and scores accurately', () {
    final coding = matchAtlasActsForPrompt('Debug this TypeScript timetable API');
    expect(coding.isNotEmpty, isTrue);
    expect(coding.every((a) => a.category == 'Thinking, Coding & Work'), isTrue);

    final cosmic = matchAtlasActsForPrompt('Show me a supernova star magic trick');
    expect(cosmic.every((a) => a.category == 'Cosmic & Magic Acts'), isTrue);

    final subset = kAtlasAnimations.take(3).toList();
    final picked = pickRandomAtlasAct(subset, [subset[0].id, subset[1].id]);
    expect(picked.id, subset[2].id);
  });

  test('MochiConfig serializes and defaults to transparent Sunset Peach theme matching Web', () {
    const def = MochiConfig();
    expect(def.useWeb3D, isFalse);
    expect(def.atlasBgTheme, 'workspace');
    expect(def.atlasPresetName, 'Sunset Peach');
    expect(def.atlasBodyColor, 0xFFFFEDD5);
    expect(def.atlasAccessory, 'crown');

    final cfg = MochiConfig.fromJson({
      'persona': 'atlas',
      'atlasPresetName': 'Cyber Neon',
      'atlasEarStyle': 'halo',
      'atlasAccessory': 'crown',
      'atlasScale': 9.0,
      'atlasAnimSpeed': 0.1,
    });
    expect(cfg.persona, 'atlas');
    expect(cfg.atlasPresetName, 'Cyber Neon');
    expect(cfg.atlasEarStyle, 'halo');
    expect(cfg.atlasAccessory, 'crown');
    expect(cfg.atlasScale, 1.35);
    expect(cfg.atlasAnimSpeed, 0.5);
  });

  testWidgets('AtlasCopilotScreen renders mobile horizontal mode strip and 56+ acts browser',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = AcademicsService(dio: Dio(), autoInit: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_StudentTestAuthRepo()),
          academicsServiceProvider.overrideWith((ref) => service),
        ],
        child: const MaterialApp(home: AtlasCopilotScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AtlasAvatarWidget), findsOneWidget);
    expect(find.text('Ask Atlas AI Anything'), findsOneWidget);
    expect(find.text('SUGGESTED STARTERS'), findsOneWidget);
    expect(find.text('Refresh Prompts'), findsOneWidget);
    expect(find.text('Clarity: Balanced'), findsOneWidget);
    expect(find.text('56+ Acts'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('56+ Acts'));
    await tester.pumpAndSettle();
    expect(find.text('56+ Choreographed Acts'), findsOneWidget);
    expect(find.text('Surprise Me'), findsOneWidget);

    await tester.ensureVisible(find.text('Atlas Studio'));
    await tester.tap(find.text('Atlas Studio'));
    await tester.pumpAndSettle();
    expect(find.text('ATLAS COLOR THEMES (8 PRESETS)'), findsOneWidget);
  });

  testWidgets('CampusAcademicsScreen mobile shows Student Info chip and All Hub sheet without drawer',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = AcademicsService(dio: Dio(), autoInit: false);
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
          authRepositoryProvider.overrideWithValue(_StudentTestAuthRepo()),
          academicsServiceProvider.overrideWith((ref) => service),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              ref.watch(authControllerProvider);
              return const CampusAcademicsScreen();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verifies Orbit Academics mobile header, single-row filter bar & All Directory sheet
    expect(find.text('Academics'), findsOneWidget);
    expect(find.text('Timetable'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student ID'));
    await tester.pumpAndSettle();
    expect(find.text('231010042'), findsWidgets);
    expect(find.text('9.1 / 10.0'), findsOneWidget);
    expect(find.text('Edit Info'), findsOneWidget);
  });

  testWidgets('AtlasMarkdownView renders structured headings, GFM tables, and fenced code blocks cleanly',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: AtlasMarkdownView(
              content: '''## Decision Summary
| Decision | Recommendation |
| :--- | :--- |
| Web | Next.js |
| API | NestJS |

```dart
void main() => print('Atlas');
```''',
              textMain: Color(0xFF0F172A),
              textMuted: Color(0xFF64748B),
              border: Color(0xFFE2E8F0),
              isDark: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Decision Summary'), findsOneWidget);
    expect(find.byType(Table), findsOneWidget);
    expect(find.text('Next.js'), findsWidgets);
    expect(find.text('DART'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
  });
}
