import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/admin_page.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/profile_page.dart';
import '../../features/predictions/quiniela_page.dart';
import '../../features/preseason/preseason_page.dart';
import '../../features/schedule/home_page.dart';
import '../../features/schedule/schedule_page.dart';
import '../../features/teams/team_detail_page.dart';
import '../../features/teams/teams_page.dart';
import '../shell/app_shell.dart';
import '../shell/placeholder_page.dart';
import '../supabase/supabase_client.dart';

/// Avisa al router cuando cambia la sesion para que reevalue `redirect`.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

StatefulShellBranch _placeholderBranch(String path, String title) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        builder: (context, state) => PlaceholderPage(title: title),
      ),
    ],
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(supabaseClientProvider).auth;
  final refresh = _AuthRefresh(auth.onAuthStateChange);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = auth.currentSession != null;
      final atLogin = state.matchedLocation == '/login';
      if (!loggedIn) return atLogin ? null : '/login';
      if (atLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(
        path: '/perfil',
        builder: (context, state) => const ProfilePage(),
      ),
      GoRoute(path: '/admin', builder: (context, state) => const AdminPage()),
      // El orden de las ramas debe coincidir con AppShell.tabs.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const HomePage(),
                routes: [
                  GoRoute(
                    path: 'calendario',
                    builder: (context, state) => const SchedulePage(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/equipos',
                builder: (context, state) => const TeamsPage(),
                routes: [
                  GoRoute(
                    path: ':teamId',
                    builder: (context, state) =>
                        TeamDetailPage(teamId: state.pathParameters['teamId']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/quiniela',
                builder: (context, state) => const QuinielaPage(),
                routes: [
                  GoRoute(
                    path: 'pretemporada',
                    builder: (context, state) => const PreseasonPage(),
                  ),
                ],
              ),
            ],
          ),
          _placeholderBranch('/ligas', 'Ligas'),
          _placeholderBranch('/ranking', 'Ranking'),
        ],
      ),
    ],
  );
});
