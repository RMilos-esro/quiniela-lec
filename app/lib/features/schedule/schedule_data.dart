import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';
import '../teams/teams_data.dart';

class Series {
  const Series({
    required this.id,
    required this.stage,
    required this.roundLabel,
    required this.bestOf,
    required this.scheduledAt,
    required this.status,
    required this.teamAId,
    required this.teamBId,
    required this.scoreA,
    required this.scoreB,
  });

  factory Series.fromJson(Map<String, dynamic> j) => Series(
    id: j['id'] as String,
    stage: j['stage'] as String,
    roundLabel: j['round_label'] as String?,
    bestOf: (j['best_of'] as num).toInt(),
    scheduledAt: DateTime.parse(j['scheduled_at'] as String),
    status: j['status'] as String,
    teamAId: j['team_a_id'] as String?,
    teamBId: j['team_b_id'] as String?,
    scoreA: (j['score_a'] as num?)?.toInt(),
    scoreB: (j['score_b'] as num?)?.toInt(),
  );

  final String id;
  final String stage;
  final String? roundLabel;
  final int bestOf;
  final DateTime scheduledAt;
  final String status;
  final String? teamAId;
  final String? teamBId;
  final int? scoreA;
  final int? scoreB;

  bool get isFinished => status == 'finished';
  bool get isPlayoffs => stage == 'playoffs';

  /// Victorias necesarias para ganar: 2 en Bo3, 3 en Bo5.
  int get winsNeeded => bestOf ~/ 2 + 1;
}

class StandingRow {
  const StandingRow({
    required this.team,
    required this.seriesW,
    required this.seriesL,
    required this.gameW,
    required this.gameL,
    this.tiedUnresolved = false,
  });

  final Team team;

  /// True si, con la liga regular terminada, los datos no bastan para
  /// desempatar a este equipo (decide Riot: tiempo de victoria, partido de
  /// desempate...).
  final bool tiedUnresolved;
  final int seriesW;
  final int seriesL;
  final int gameW;
  final int gameL;

  int get gameDiff => gameW - gameL;
}

/// Todas las series del split actual, por fecha.
final seriesProvider = FutureProvider<List<Series>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final split = await ref.watch(currentSplitProvider.future);
  final rows = await client
      .from('series')
      .select(
        'id, stage, round_label, best_of, scheduled_at, status, '
        'score_a, score_b, team_a_id, team_b_id',
      )
      .eq('split_id', split.id)
      .order('scheduled_at');
  return [for (final r in rows) Series.fromJson(r)];
});

/// Equipos indexados por id, para resolver los dos lados de cada serie.
final teamsByIdProvider = Provider<Map<String, Team>>((ref) {
  return ref
      .watch(teamsProvider)
      .when(
        data: (list) => {for (final t in list) t.id: t},
        loading: () => <String, Team>{},
        error: (error, stack) => <String, Team>{},
      );
});

/// Clasificacion de liga regular, calculada en la app a partir de las series.
/// Incluye a todos los equipos, aunque aun no hayan jugado.
final standingsProvider = Provider<AsyncValue<List<StandingRow>>>((ref) {
  final teams = ref
      .watch(teamsProvider)
      .when(
        data: (t) => t,
        loading: () => const <Team>[],
        error: (error, stack) => const <Team>[],
      );
  return ref
      .watch(seriesProvider)
      .whenData((list) => computeStandings(list, teams));
});

class _Acc {
  _Acc(this.team);

  final Team team;
  int seriesW = 0;
  int seriesL = 0;
  int gameW = 0;
  int gameL = 0;
  final Map<String, int> h2hSeries = {}; // series ganadas a cada rival
  final Map<String, int> h2hGames = {}; // diferencia de partidas con cada rival
  final Set<String> beaten = {}; // rivales a los que ha ganado
}

class _TieKey {
  const _TieKey(this.h2hWins, this.h2hDiff, this.winPct, this.sov);

  final int h2hWins;
  final int h2hDiff;
  final double winPct;
  final int sov;

  int compareTo(_TieKey o) {
    final a = h2hWins.compareTo(o.h2hWins);
    if (a != 0) return a;
    final b = h2hDiff.compareTo(o.h2hDiff);
    if (b != 0) return b;
    final c = winPct.compareTo(o.winPct);
    if (c != 0) return c;
    return sov.compareTo(o.sov);
  }
}

/// Orden: victorias de serie; y, entre empatados, duelo directo (series y
/// diferencia de partidas entre los empatados), porcentaje de partidas
/// ganadas y fuerza de victoria (suma de victorias de los rivales vencidos).
/// Es una aproximacion: el criterio oficial de 2027 aun no esta publicado y
/// el tiempo de victoria o el partido de desempate no se pueden calcular.
List<StandingRow> computeStandings(List<Series> all, Iterable<Team> teams) {
  final acc = <String, _Acc>{for (final t in teams) t.id: _Acc(t)};
  final regular = all.where((s) => !s.isPlayoffs).toList();

  for (final s in regular.where((s) => s.isFinished)) {
    final a = acc[s.teamAId];
    final b = acc[s.teamBId];
    if (a == null || b == null) continue;
    final sa = s.scoreA ?? 0;
    final sb = s.scoreB ?? 0;
    a.gameW += sa;
    a.gameL += sb;
    b.gameW += sb;
    b.gameL += sa;
    a.h2hGames[b.team.id] = (a.h2hGames[b.team.id] ?? 0) + (sa - sb);
    b.h2hGames[a.team.id] = (b.h2hGames[a.team.id] ?? 0) + (sb - sa);
    if (sa > sb) {
      a.seriesW++;
      b.seriesL++;
      a.h2hSeries[b.team.id] = (a.h2hSeries[b.team.id] ?? 0) + 1;
      a.beaten.add(b.team.id);
    } else if (sb > sa) {
      b.seriesW++;
      a.seriesL++;
      b.h2hSeries[a.team.id] = (b.h2hSeries[a.team.id] ?? 0) + 1;
      b.beaten.add(a.team.id);
    }
  }

  // Claves de desempate: el duelo directo se calcula solo entre los equipos
  // que comparten el mismo numero de series ganadas.
  final groups = <int, List<_Acc>>{};
  for (final a in acc.values) {
    groups.putIfAbsent(a.seriesW, () => []).add(a);
  }
  final keys = <String, _TieKey>{};
  for (final group in groups.values) {
    for (final a in group) {
      var h2hWins = 0;
      var h2hDiff = 0;
      for (final o in group) {
        if (identical(o, a)) continue;
        h2hWins += a.h2hSeries[o.team.id] ?? 0;
        h2hDiff += a.h2hGames[o.team.id] ?? 0;
      }
      final played = a.gameW + a.gameL;
      var sov = 0;
      for (final id in a.beaten) {
        sov += acc[id]?.seriesW ?? 0;
      }
      keys[a.team.id] = _TieKey(
        h2hWins,
        h2hDiff,
        played == 0 ? 0 : a.gameW / played,
        sov,
      );
    }
  }

  final list = acc.values.toList();
  list.sort((x, y) {
    final bySeries = y.seriesW.compareTo(x.seriesW);
    if (bySeries != 0) return bySeries;
    final byKey = keys[y.team.id]!.compareTo(keys[x.team.id]!);
    if (byKey != 0) return byKey;
    return x.team.name.compareTo(y.team.name);
  });

  bool tied(_Acc x, _Acc y) =>
      x.seriesW == y.seriesW &&
      keys[x.team.id]!.compareTo(keys[y.team.id]!) == 0;

  // Solo se marcan empates sin resolver cuando la liga regular ha terminado.
  final seasonDone = regular.isNotEmpty && regular.every((s) => s.isFinished);

  return [
    for (var i = 0; i < list.length; i++)
      StandingRow(
        team: list[i].team,
        seriesW: list[i].seriesW,
        seriesL: list[i].seriesL,
        gameW: list[i].gameW,
        gameL: list[i].gameL,
        tiedUnresolved:
            seasonDone &&
            ((i > 0 && tied(list[i - 1], list[i])) ||
                (i < list.length - 1 && tied(list[i], list[i + 1]))),
      ),
  ];
}
