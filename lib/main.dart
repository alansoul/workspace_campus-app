// ============================================================================
// main.dart
// Purpose: Application entrypoint, optional Sentry initialization, and root
//   `MaterialApp` theme & authentication gate.
// Role in app: Wraps the app in Riverpod `ProviderScope`, applies light/dark
//   themes from `appThemeProvider`, and switches between `LoginScreen`, the
//   branded Northstar loader, and `DashboardShell` via `authControllerProvider`.
// ============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:campus_mobile/core/constants/app_colors.dart';
import 'package:campus_mobile/core/theme/app_theme.dart';
import 'package:campus_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:campus_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:campus_mobile/features/dashboard/presentation/screens/dashboard_shell.dart';
import 'package:campus_mobile/shared/widgets/northstar_logo.dart';

/// Optional Sentry DSN supplied at build time via `--dart-define=SENTRY_DSN`.
const String _sentryDsn = String.fromEnvironment('SENTRY_DSN');

/// Initializes Flutter bindings, enables Sentry when `SENTRY_DSN` is set,
/// and mounts `CampusWorkspaceApp` inside a Riverpod `ProviderScope`.
Future<void> main() async {
  // Ensure platform channels and plugins are ready before running async setup.
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Sentry crash/performance reporting only when a DSN is provided.
  if (_sentryDsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) {
        options.dsn = _sentryDsn;
        options.tracesSampleRate = 0.2;
        options.sendDefaultPii = false;
      },
      appRunner: () => runApp(const ProviderScope(child: CampusWorkspaceApp())),
    );
    return;
  }

  // Launch directly without Sentry when running locally or unconfigured.
  runApp(const ProviderScope(child: CampusWorkspaceApp()));
}

/// Root application widget configuring Material 3 themes and auth routing.
class CampusWorkspaceApp extends ConsumerWidget {
  /// Creates the root `CampusWorkspaceApp`.
  const CampusWorkspaceApp({super.key});

  /// Builds the `MaterialApp` reacting to auth session and theme changes.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch authentication state and persisted dark/light theme settings.
    final authState = ref.watch(authControllerProvider);
    final themeCfg = ref.watch(appThemeProvider);

    return MaterialApp(
      title: 'Northstar Campus',
      debugShowCheckedModeBanner: false,
      themeMode: themeCfg.isDark ? ThemeMode.dark : ThemeMode.light,
      // Light pastel theme using Plus Jakarta Sans typography.
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppColors.pastelCream,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6366F1),
          brightness: Brightness.light,
        ),
        textTheme: GoogleFonts.plusJakartaSansTextTheme(),
      ),
      // Dark obsidian theme matching AppColors dark palette tokens.
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.darkBackground,
        cardColor: AppColors.darkSurface,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF38BDF8),
          brightness: Brightness.dark,
          surface: AppColors.darkSurface,
        ),
        textTheme: GoogleFonts.plusJakartaSansTextTheme(
          ThemeData.dark().textTheme,
        ),
      ),
      // Smoothly crossfade between splash loader, login, and main workspace.
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: authState.when(
          data: (user) {
            // Unauthenticated users land on LoginScreen; signed-in users enter DashboardShell.
            if (user == null) return const LoginScreen(key: ValueKey('login'));
            return const DashboardShell(key: ValueKey('dashboard'));
          },
          // Branded Northstar loading screen while restoring stored session state.
          loading: () => const Scaffold(
            key: ValueKey('loading'),
            backgroundColor: Color(0xFFF6F9FF),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NorthstarLogo(
                    size: 76,
                    mode: NorthstarLogoMode.loader,
                    interactive3d: false,
                  ),
                  SizedBox(height: 18),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF0B57D0),
                        ),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Loading...',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Fall back safely to LoginScreen if initial session restoration fails.
          error: (error, stack) => const LoginScreen(key: ValueKey('error-login')),
        ),
      ),
    );
  }
}
