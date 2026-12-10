import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';

const playerStatsSeasons = [2027, 2026]; // más reciente primero

const _competitionNames = {
  'EWC': 'Esports World Cup',
  'FST': 'First Stand',
  'MSI': 'Mid-Season Invitational',
  'WLDs': 'Worlds',
  'EM': 'EMEA Masters',
  'LFL': 'LFL (Francia)',
  'LCP': 'LCP (Pacifico)',
  'LCS': 'LCS (Norteamerica)',
  'LPL': 'LPL (China)',
  'LCKC': 'LCK Challengers',
  'CBLOL': 'CBLOL (Brasil)',
  'TCL': 'TCL (Turquia)',
  'KeSPA Cup': 'KeSPA Cup',
};

/// Codigo de competicion con su nombre cuando se conoce ('EWC · Esports World
/// Cup'). Los codigos sin entrada (DCGI, WSCI, AM, LES...) se muestran tal cual:
/// anade aqui su nombre cuando lo tengas claro.
String competitionLabel(String code) {
  final name = _competitionNames[code];
  return name == null || name == code ? code : '$code · $name';
}

class PlayerChampionStats {
  const PlayerChampionStats({
    required this.champion,
    required this.games,
    required this.wins,
    this.kills,
    this.deaths,
    this.assists,
  });

  final String champion;
  final int games;
  final int wins;
  final int? kills;
  final int? deaths;
  final int? assists;

  double get winRatePercent => games == 0 ? 0 : wins * 100 / games;

  double? get kda {
    if (kills == null || deaths == null || assists == null) return null;
    return (kills! + assists!) / (deaths! == 0 ? 1 : deaths!);
  }
}

enum PlayerChampionSortOption { winRate, games }

List<PlayerChampionStats> sortPlayerChampionStats(
  List<PlayerChampionStats> champions, {
  required PlayerChampionSortOption sortBy,
  required bool ascending,
}) {
  final sorted = [...champions];
  sorted.sort((a, b) {
    final comparison = switch (sortBy) {
      PlayerChampionSortOption.winRate => a.winRatePercent.compareTo(
        b.winRatePercent,
      ),
      PlayerChampionSortOption.games => a.games.compareTo(b.games),
    };
    if (comparison != 0) return ascending ? comparison : -comparison;
    return a.champion.compareTo(b.champion);
  });
  return sorted;
}

class PlayerSeasonStats {
  const PlayerSeasonStats({
    required this.season,
    required this.competition,
    required this.games,
    required this.wins,
    required this.kills,
    required this.deaths,
    required this.assists,
    required this.dpm,
    required this.vspm,
    required this.champions,
  });

  final int season;
  final String competition;
  final int games;
  final int wins;
  final int? kills;
  final int? deaths;
  final int? assists;
  final double? dpm;
  final double? vspm;
  final List<PlayerChampionStats> champions;

  String get key => '$season|$competition';

  double get winRatePercent => games == 0 ? 0 : wins * 100 / games;

  double? get kda {
    if (kills == null || deaths == null || assists == null) return null;
    return (kills! + assists!) / (deaths! == 0 ? 1 : deaths!);
  }
}

int? _toInt(dynamic value) => value is num ? value.toInt() : null;
double? _toDouble(dynamic value) => value is num ? value.toDouble() : null;

final playerStatsProvider = FutureProvider<Map<String, List<PlayerSeasonStats>>>((
  ref,
) async {
  final client = ref.watch(supabaseClientProvider);
  final seasonRows = await client
      .from('player_season_stats')
      .select(
        'player_id, season, competition, games, wins, kills, deaths, assists, dpm, vspm',
      )
      .inFilter('season', playerStatsSeasons);
  final championRows = <Map<String, dynamic>>[];
  var start = 0;
  while (true) {
    final page = await client
        .from('player_champion_stats')
        .select(
          'player_id, season, competition, champion, games, wins, kills, deaths, assists',
        )
        .inFilter('season', playerStatsSeasons)
        .order('player_id')
        .order('competition')
        .order('games', ascending: false)
        .order('champion')
        .range(start, start + 499);
    championRows.addAll(page);
    if (page.isEmpty) break;
    start += page.length;
  }

  final championsByPlayer = <String, Map<String, List<PlayerChampionStats>>>{};
  for (final row in championRows) {
    final playerId = row['player_id'] as String;
    final competition = row['competition'] as String;
    championsByPlayer
        .putIfAbsent(playerId, () => {})
        .putIfAbsent('${row['season']}|$competition', () => [])
        .add(
          PlayerChampionStats(
            champion: row['champion'] as String,
            games: (row['games'] as num).toInt(),
            wins: (row['wins'] as num).toInt(),
            kills: _toInt(row['kills']),
            deaths: _toInt(row['deaths']),
            assists: _toInt(row['assists']),
          ),
        );
  }

  final statsByPlayer = <String, List<PlayerSeasonStats>>{};
  for (final row in seasonRows) {
    final playerId = row['player_id'] as String;
    final competition = row['competition'] as String;
    statsByPlayer
        .putIfAbsent(playerId, () => [])
        .add(
          PlayerSeasonStats(
            season: (row['season'] as num).toInt(),
            competition: competition,
            games: (row['games'] as num).toInt(),
            wins: (row['wins'] as num).toInt(),
            kills: _toInt(row['kills']),
            deaths: _toInt(row['deaths']),
            assists: _toInt(row['assists']),
            dpm: _toDouble(row['dpm']),
            vspm: _toDouble(row['vspm']),
            champions:
                championsByPlayer[playerId]?['${(row['season'] as num).toInt()}|$competition'] ??
                const <PlayerChampionStats>[],
          ),
        );
  }

  for (final stats in statsByPlayer.values) {
    stats.sort((a, b) {
      if (a.season != b.season) return b.season.compareTo(a.season);
      if (a.competition == 'LEC' && b.competition != 'LEC') return -1;
      if (b.competition == 'LEC' && a.competition != 'LEC') return 1;
      final byGames = b.games.compareTo(a.games);
      return byGames != 0 ? byGames : a.competition.compareTo(b.competition);
    });
  }
  return statsByPlayer;
});
