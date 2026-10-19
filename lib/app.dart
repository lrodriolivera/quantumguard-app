import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/documents/document_detail_screen.dart';
import 'features/documents/documents_screen.dart';
import 'features/kem/kem_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/security/app_lock_gate.dart';
import 'features/sign/sign_screen.dart';
import 'features/shell/home_shell.dart';
import 'features/verify/verify_screen.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  late final GoRouter _router;
  late final Listenable _authRefresh;

  @override
  void initState() {
    super.initState();
    final notifier = ValueNotifier<bool>(true);
    ref.listenManual(authProvider, (prev, next) {
      if (prev?.isAuthenticated != next.isAuthenticated ||
          prev?.user?.id != next.user?.id) {
        notifier.value = !notifier.value;
      }
    });
    _authRefresh = notifier;

    _router = GoRouter(
      initialLocation: '/',
      refreshListenable: _authRefresh,
      debugLogDiagnostics: false,
      redirect: (context, state) {
        final auth = ref.read(authProvider);
        final loc = state.matchedLocation;
        final isAuthRoute = loc == '/login' || loc == '/register';
        if (!auth.isAuthenticated && !isAuthRoute) return '/login';
        if (auth.isAuthenticated && isAuthRoute) return '/';
        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) => const RegisterScreen(),
        ),
        ShellRoute(
          builder: (context, state, child) => HomeShell(child: child),
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const DashboardScreen(),
            ),
            GoRoute(
              path: '/sign',
              builder: (context, state) => const SignScreen(),
            ),
            GoRoute(
              path: '/documents',
              builder: (context, state) => const DocumentsScreen(),
            ),
            GoRoute(
              path: '/documents/:id',
              builder: (context, state) => DocumentDetailScreen(
                documentId: state.pathParameters['id']!,
              ),
            ),
            GoRoute(
              path: '/verify',
              builder: (context, state) => const VerifyScreen(),
            ),
            GoRoute(
              path: '/kem',
              builder: (context, state) => const KemScreen(),
            ),
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: _router,
      builder: (context, child) => AppLockGate(child: child!),
    );
  }
}
