import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:campus_mobile/core/design_system/orbit_tokens.dart';
import 'package:campus_mobile/core/theme/app_theme.dart';
import 'package:campus_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:campus_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:campus_mobile/features/dashboard/presentation/screens/dashboard_shell.dart';
import 'package:campus_mobile/shared/widgets/northstar_logo.dart';

const String _sentryDsn = String.fromEnvironment('SENTRY_DSN');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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

  runApp(const ProviderScope(child: CampusWorkspaceApp()));
}

class CampusWorkspaceApp extends ConsumerWidget {
  const CampusWorkspaceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final themeCfg = ref.watch(appThemeProvider);

    return MaterialApp(
      title: 'Northstar Orbit',
      debugShowCheckedModeBanner: false,
      themeMode: themeCfg.isDark ? ThemeMode.dark : ThemeMode.light,
      theme: OrbitThemeData.light(),
      darkTheme: OrbitThemeData.dark(),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: authState.when(
          data: (user) {
            if (user == null) return const LoginScreen(key: ValueKey('login'));
            return const DashboardShell(key: ValueKey('dashboard'));
          },
          loading: () => const Scaffold(
            key: ValueKey('loading'),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NorthstarLogo(
                    size: 72,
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
                          color: OrbitColors.indigo,
                        ),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Loading workspace...',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          error: (error, stack) => const LoginScreen(key: ValueKey('error-login')),
        ),
      ),
    );
  }
}
