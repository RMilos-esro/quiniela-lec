import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';
import '../auth/auth_providers.dart';
import '../teams/teams_data.dart';

class League {
  const League({
    required this.id,
    required this.name,
    required this.description,
    required this.inviteCode,
    required this.ownerId,
  });

  factory League.fromJson(Map<String, dynamic> j) => League(
    id: j['id'] as String,
    name: j['name'] as String,
    description: j['description'] as String?,
    inviteCode: j['invite_code'] as String,
    ownerId: j['owner_id'] as String,
  );

  final String id;
  final String name;
  final String? description;
  final String inviteCode;
  final String ownerId;
}

class LeaderRow {
  const LeaderRow({
    required this.rank,
    required this.userId,
    required this.username,
    required this.points,
    required this.hits,
    required this.exacts,
  });

  factory LeaderRow.fromJson(Map<String, dynamic> j) => LeaderRow(
    rank: (j['rank'] as num).toInt(),
    userId: j['user_id'] as String,
    username: j['username'] as String,
    points: (j['points'] as num).toInt(),
    hits: (j['hits'] as num).toInt(),
    exacts: (j['exacts'] as num).toInt(),
  );

  final int rank;
  final String userId;
  final String username;
  final int points;
  final int hits;
  final int exacts;
}

/// Mi posicion real en el ranking global (el listado solo trae el top 200).
class MyGlobalRank {
  const MyGlobalRank({
    required this.rank,
    required this.points,
    required this.total,
  });

  final int rank;
  final int points;
  final int total;
}

/// Prediccion de un miembro de la liga para una serie ya empezada.
class LeaguePick {
  const LeaguePick({
    required this.userId,
    required this.username,
    required this.seriesId,
    required this.winnerId,
    required this.loserWins,
  });

  factory LeaguePick.fromJson(Map<String, dynamic> j) => LeaguePick(
    userId: j['user_id'] as String,
    username: j['username'] as String,
    seriesId: j['series_id'] as String,
    winnerId: j['predicted_winner_id'] as String,
    loserWins: (j['predicted_loser_wins'] as num).toInt(),
  );

  final String userId;
  final String username;
  final String seriesId;
  final String winnerId;
  final int loserWins;
}

class LeaguePreseasonPick {
  const LeaguePreseasonPick({
    required this.userId,
    required this.username,
    required this.championId,
    required this.playoffIds,
  });

  factory LeaguePreseasonPick.fromJson(Map<String, dynamic> j) =>
      LeaguePreseasonPick(
        userId: j['user_id'] as String,
        username: j['username'] as String,
        championId: j['champion_team_id'] as String,
        playoffIds: [
          for (final id in j['playoff_team_ids'] as List<dynamic>) id as String,
        ],
      );

  final String userId;
  final String username;
  final String championId;
  final List<String> playoffIds;
}

List<Map<String, dynamic>> _rows(dynamic data) => [
  for (final r in data as List<dynamic>) r as Map<String, dynamic>,
];

// Todos los proveedores de abajo dependen del usuario con sesion: asi, al
// cambiar de cuenta en el mismo dispositivo no queda en cache nada de la
// anterior.

/// Ligas a las que pertenezco (la base de datos solo devuelve las mias).
final myLeaguesProvider = FutureProvider<List<League>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) return [];
  final rows = await client
      .from('leagues')
      .select('id, name, description, invite_code, owner_id')
      .order('created_at');
  return [for (final r in rows) League.fromJson(r)];
});

final leagueLeaderboardProvider =
    FutureProvider.family<List<LeaderRow>, String>((ref, leagueId) async {
      final client = ref.watch(supabaseClientProvider);
      final split = await ref.watch(currentSplitProvider.future);
      await ref.watch(authUserIdProvider.future);
      final data = await client.rpc(
        'league_leaderboard',
        params: {'p_league': leagueId, 'p_split': split.id},
      );
      return [for (final r in _rows(data)) LeaderRow.fromJson(r)];
    });

/// Top 200 del ranking global.
final globalLeaderboardProvider = FutureProvider<List<LeaderRow>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final split = await ref.watch(currentSplitProvider.future);
  await ref.watch(authUserIdProvider.future);
  final data = await client.rpc(
    'global_leaderboard',
    params: {'p_split': split.id},
  );
  return [for (final r in _rows(data)) LeaderRow.fromJson(r)];
});

/// Mi posicion y el total de jugadores, aunque este fuera del top 200.
final myGlobalRankProvider = FutureProvider<MyGlobalRank?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final split = await ref.watch(currentSplitProvider.future);
  await ref.watch(authUserIdProvider.future);
  final data = await client.rpc(
    'my_global_rank',
    params: {'p_split': split.id},
  );
  final rows = _rows(data);
  if (rows.isEmpty) return null;
  final r = rows.first;
  return MyGlobalRank(
    rank: (r['rank'] as num).toInt(),
    points: (r['points'] as num).toInt(),
    total: (r['total'] as num).toInt(),
  );
});

/// Predicciones de los miembros de una liga en series que ya han empezado.
final leaguePicksProvider = FutureProvider.family<List<LeaguePick>, String>((
  ref,
  leagueId,
) async {
  final client = ref.watch(supabaseClientProvider);
  final split = await ref.watch(currentSplitProvider.future);
  await ref.watch(authUserIdProvider.future);
  final data = await client.rpc(
    'league_picks',
    params: {'p_league': leagueId, 'p_split': split.id},
  );
  return [for (final r in _rows(data)) LeaguePick.fromJson(r)];
});

/// Pretemporada de los miembros; el servidor solo la devuelve tras el cierre.
final leaguePreseasonProvider =
    FutureProvider.family<List<LeaguePreseasonPick>, String>((
      ref,
      leagueId,
    ) async {
      final client = ref.watch(supabaseClientProvider);
      final split = await ref.watch(currentSplitProvider.future);
      await ref.watch(authUserIdProvider.future);
      final data = await client.rpc(
        'league_preseason_picks',
        params: {'p_league': leagueId, 'p_split': split.id},
      );
      return [for (final r in _rows(data)) LeaguePreseasonPick.fromJson(r)];
    });
