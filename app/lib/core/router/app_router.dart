import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/admin/admin_page.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/profile_page.dart';
import '../../features/leagues/join_page.dart';
import '../../features/leagues/league_detail_page.dart';
import '../../features/leagues/leagues_page.dart';
import '../../features/predictions/quiniela_page.dart';
import '../../features/preseason/preseason_page.dart';
import '../../features/ranking/ranking_page.dart';
import '../../features/schedule/home_page.dart';
import '../../features/schedule/schedule_page.dart';
import '../../features/teams/player_detail_page.dart';
import '../../features/teams/team_detail_page.dart';
import '../../features/teams/teams_page.dart';
import '../shell/app_shell.dart';
import '../supabase/supabase_client.dart';

/// Avisa al router cuando cambia la sesion para que reevalue `redirect`.
/// Ademas, al iniciar sesion se asegura de que el usuario tenga su perfil
/// (las ligas, las predicciones y la pretemporada dependen de el).
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<AuthState> stream, SupabaseClient client) {
    _sub = stream.listen((state) {
      final uid = state.session?.user.id;
      if (uid != null && uid != _ensuredFor) {
        _ensuredFor = uid;
        unawaited(_ensureProfile(client, uid));
      }
      notifyListeners();
    });
  }

  late final StreamSubscription<AuthState> _sub;
  String? _ensuredFor;

  Future<void> _ensureProfile(SupabaseClient client, String uid) async {
    // Cualquier fallo (tambien de red, no solo PostgrestException) se
    // reintenta unas veces; si se agotan, se libera `_ensuredFor` para que el
    // proximo evento de sesion lo vuelva a intentar.
    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        await client.rpc('ensure_profile');
        return;
      } catch (error) {
        debugPrint('Could not ensure profile (attempt $attempt): $error');
        if (attempt < 3) {
          await Future<void>.delayed(Duration(seconds: 2 * attempt));
        }
      }
    }
    if (_ensuredFor == uid) _ensuredFor = null;
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final auth = client.auth;
  final refresh = _AuthRefresh(auth.onAuthStateChange, client);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = auth.currentSession != null;
      final atLogin = state.matchedLocation == '/login';
      if (!loggedIn) {
        if (atLogin) return null;
        // Un enlace de invitacion recuerda a donde volver tras el login.
        final from = state.matchedLocation.startsWith('/join/')
            ? '?from=${Uri.encodeComponent(state.matchedLocation)}'
            : '';
        return '/login$from';
      }
      if (atLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) =>
            LoginPage(next: state.uri.queryParameters['from']),
      ),
      GoRoute(
        path: '/perfil',
        builder: (context, state) => const ProfilePage(),
      ),
      GoRoute(path: '/admin', builder: (context, state) => const AdminPage()),
      GoRoute(
        path: '/join/:code',
        builder: (context, state) =>
            JoinPage(code: state.pathParameters['code']!),
      ),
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
                    routes: [
                      GoRoute(
                        path: 'jugadores/:playerId',
                        builder: (context, state) => PlayerDetailPage(
                          teamId: state.pathParameters['teamId']!,
                          playerId: state.pathParameters['playerId']!,
                        ),
                      ),
                    ],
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
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ligas',
                builder: (context, state) => const LeaguesPage(),
                routes: [
                  GoRoute(
                    path: ':leagueId',
                    builder: (context, state) => LeagueDetailPage(
                      leagueId: state.pathParameters['leagueId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ranking',
                builder: (context, state) => const RankingPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
