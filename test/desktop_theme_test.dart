import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:campus_mobile/core/services/activity_tracker.dart';
import 'package:campus_mobile/core/theme/app_theme.dart';
import 'package:campus_mobile/features/auth/data/auth_repository.dart';
import 'package:campus_mobile/features/auth/data/models/user_model.dart';
import 'package:campus_mobile/features/dashboard/presentation/screens/dashboard_shell.dart';
import 'package:campus_mobile/features/dashboard/presentation/widgets/desktop_bento_dashboard.dart';
import 'package:campus_mobile/shared/widgets/obsidian_moon_toggle.dart';
import 'widget_test.dart';

class _SignedInFakeAuthRepository extends FakeAuthRepository {
  @override
  Future<UserModel?> getProfile() async => UserModel(
        id: 'u1',
        email: 'alan@iiitnr.edu.in',
        username: 'alan',
        fullName: 'Alan Turing',
        role: 'STUDENT',
        universityId: 'iiitnr',
        universityName: 'IIIT Naya Raipur',
        accountType: 'UNIVERSITY',
      );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('AppThemeConfig serializes accents, backdrop, speed and clamps bounds', () {
    final parsed = AppThemeConfig.fromJson({
      'isDark': true,
      'accent': 'amethyst',
      'studioBackdrop': true,
      'speed': 9.0,
    });
    expect(parsed.isDark, isTrue);
    expect(parsed.accent, ObsidianToggleAccent.amethyst);
    expect(parsed.studioBackdrop, isTrue);
    expect(parsed.speed, 2.0);
  });

  test('WorkspaceActivityNotifier tracks questions & classifies categories', () {
    final notifier = WorkspaceActivityNotifier();
    notifier.recordQuestion('Calculate my 75% attendance buffer in CSE');
    notifier.recordQuestion('Are there any Flutter freelance bounties?');

    expect(notifier.state.questions.length, 2);
    expect(notifier.state.questions.first.category, 'Marketplace');
    expect(notifier.state.questions.last.category, 'Academics');

    final today = WorkspaceActivityNotifier.todayLabel();
    expect(notifier.state.weeklyBuckets[today]?['Academics'], 1);
    expect(notifier.state.weeklyBuckets[today]?['Marketplace'], 1);
  });

  testWidgets('ObsidianMoonToggle toggles appThemeProvider dark mode on tap', (tester) async {
    SharedPreferences.setMockInitialValues({});
    late WidgetRef capturedRef;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return const Scaffold(
                body: Center(child: ObsidianMoonToggle(width: 96)),
              );
            },
          ),
        ),
      ),
    );

    expect(capturedRef.read(appThemeProvider).isDark, isFalse);
    await tester.tap(find.byType(ObsidianMoonToggle));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(capturedRef.read(appThemeProvider).isDark, isTrue);
  });

  testWidgets('DashboardShell renders Desktop Bento at 1440x900 and preserves Mobile at 390x844',
      (tester) async {
    SharedPreferences.setMockInitialValues({});

    // Desktop viewport
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_SignedInFakeAuthRepository()),
        ],
        child: const MaterialApp(home: DashboardShell()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DesktopBentoDashboard), findsOneWidget);
    expect(find.text('Workspace Activity Pulse'), findsOneWidget);
    expect(find.text('Tracked Questions'), findsOneWidget);
    expect(find.text('Ask Atlas AI'), findsOneWidget);
    expect(find.text('👋 Wave'), findsOneWidget);
    expect(find.text('🌪️ Spin'), findsOneWidget);
    expect(find.text('💖 Love'), findsOneWidget);
    expect(find.text('🤸 Backflip'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Mobile viewport keeps mobile layout untouched
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpAndSettle();

    expect(find.byType(DesktopBentoDashboard), findsNothing);
    expect(find.text('Hello, Alan'), findsOneWidget);
    expect(find.text('Campus Academics'), findsOneWidget);
  });
}
