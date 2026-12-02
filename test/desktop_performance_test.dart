import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:campus_mobile/features/auth/data/auth_repository.dart';
import 'package:campus_mobile/features/auth/data/models/user_model.dart';
import 'package:campus_mobile/features/copilot/presentation/widgets/atlas_avatar_widget.dart';
import 'package:campus_mobile/features/dashboard/presentation/screens/dashboard_shell.dart';
import 'package:campus_mobile/features/dashboard/presentation/widgets/edge_switcher_overlay.dart';
import 'package:campus_mobile/shared/widgets/northstar_logo.dart';
import 'package:campus_mobile/shared/widgets/obsidian_moon_toggle.dart';
import 'widget_test.dart';

class _SignedInDesktopUserRepo extends FakeAuthRepository {
  @override
  Future<UserModel?> getProfile() async => UserModel(
        id: 'u1',
        email: 'alan@iiitnr.edu.in',
        username: 'alan',
        fullName: 'Alan Turing',
        role: 'STUDENT',
        universityId: 'iiitnr',
        universityName: 'IIIT Naya Raipur',
        accountType: 'INSTITUTIONAL',
      );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'DashboardShell uses lightweight idle NorthstarLogo in desktop chrome and RepaintBoundary isolation',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider
              .overrideWithValue(_SignedInDesktopUserRepo()),
        ],
        child: const MaterialApp(home: DashboardShell()),
      ),
    );
    await tester.pumpAndSettle();

    final logos = tester.widgetList<NorthstarLogo>(find.byType(NorthstarLogo)).toList();
    expect(logos, isNotEmpty);
    for (final logo in logos) {
      expect(logo.mode, NorthstarLogoMode.idle);
    }

    // RepaintBoundary must isolate animated controls from sibling desktop layout
    expect(
      find.ancestor(
        of: find.byType(ObsidianMoonToggle),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
    expect(
      find.ancestor(
        of: find.byType(AtlasAvatarWidget),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
  });

  testWidgets('EdgeSwitcherOverlay uses GPU AnimatedSlide instead of layout AnimatedPositioned',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EdgeSwitcherOverlay(
            onSelectApp: (_) {},
            onOpenAi: () {},
            child: const Center(child: Text('Workspace')),
          ),
        ),
      ),
    );

    expect(find.byType(AnimatedSlide), findsOneWidget);
    expect(find.byType(AnimatedPositioned), findsNothing);
    expect(
      find.descendant(
        of: find.byType(EdgeSwitcherOverlay),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
  });
}
