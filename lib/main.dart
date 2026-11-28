import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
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

    return MaterialApp(
      title: 'Northstar Campus',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0B57D0),
          brightness: Brightness.light,
        ),
        textTheme: GoogleFonts.interTextTheme(),
      ),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: authState.when(
          data: (user) {
            if (user == null) return const LoginScreen(key: ValueKey('login'));
            return const DashboardShell(key: ValueKey('dashboard'));
          },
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
          error: (error, stack) => const LoginScreen(key: ValueKey('error-login')),
        ),
      ),
    );
  }
}
