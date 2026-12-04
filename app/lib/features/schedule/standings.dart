import '../../core/config/app_config.dart';
import '../teams/team.dart';
import 'series_model.dart';

class StandingRow {
  const StandingRow({
    required this.team,
    required this.seriesW,
    required this.seriesL,
    required this.gameW,
    required this.gameL,
    this.tiedUnresolved = false,
    this.form = const [],
  });

  final Team team;

  /// Últimas series de liga regular, de la más antigua a la más reciente
  /// (true = victoria). Máximo 5.
  final List<bool> form;

  /// True si, con la liga regular terminada, los datos no bastan para
  /// desempatar a este equipo y el empate afecta a puestos de playoffs
  /// (decide Riot: tiempo de victoria, partido de desempate...).
  final bool tiedUnresolved;
  final int seriesW;
  final int seriesL;
  final int gameW;
  final int gameL;

  int get gameDiff => gameW - gameL;
}

class _Acc {
  _Acc(this.team);

  final Team team;
  int seriesW = 0;
  int seriesL = 0;
  int gameW = 0;
  int gameL = 0;
  final List<bool> form = [];
  final Map<String, int> h2hSeries = {}; // series ganadas a cada rival
  final Map<String, int> h2hGames = {}; // diferencia de partidas con cada rival
}

/// Clasificacion de liga regular.
///
/// Orden: victorias de serie. Entre empatados:
///  1. Duelo directo entre los empatados (series ganadas y, si sigue el
///     empate, diferencia de partidas). Es recursivo: cuando el duelo directo
///     separa al grupo en subgrupos, cada subgrupo se desempata de nuevo
///     mirando solo los enfrentamientos entre sus propios miembros.
///  2. Si el duelo directo ya no separa a nadie: porcentaje de partidas
///     ganadas y fuerza de victoria (por cada serie ganada, las victorias
///     totales del rival vencido).
///
/// Es una aproximacion: el criterio oficial de 2027 aun no esta publicado y el
/// tiempo de victoria o el partido de desempate no se pueden calcular. Los
/// equipos que siguen indistinguibles quedan por orden alfabetico.
List<StandingRow> computeStandings(
  List<Series> all,
  Iterable<Team> teams, {
  int playoffSlots = kPlayoffSlots,
}) {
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
      a.form.add(true);
      b.form.add(false);
      a.h2hSeries[b.team.id] = (a.h2hSeries[b.team.id] ?? 0) + 1;
    } else if (sb > sa) {
      b.seriesW++;
      a.seriesL++;
      b.form.add(true);
      a.form.add(false);
      b.h2hSeries[a.team.id] = (b.h2hSeries[a.team.id] ?? 0) + 1;
    }
  }

  // Grupos por victorias de serie, de mayor a menor.
  final byWins = <int, List<_Acc>>{};
  for (final a in acc.values) {
    byWins.putIfAbsent(a.seriesW, () => []).add(a);
  }
  final wins = byWins.keys.toList()..sort((x, y) => y.compareTo(x));

  // Cada bloque es un conjunto de equipos que siguen empatados entre si.
  final blocks = <List<_Acc>>[];
  for (final w in wins) {
    blocks.addAll(_resolve(byWins[w]!, acc));
  }

  // Solo se marcan empates sin resolver cuando la liga regular ha terminado.
  final seasonDone = regular.isNotEmpty && regular.every((s) => s.isFinished);

  final rows = <StandingRow>[];
  for (final block in blocks) {
    final start = rows.length;
    final tied = seasonDone && block.length > 1 && start < playoffSlots;
    final ordered = [...block]
      ..sort((x, y) => x.team.name.compareTo(y.team.name));
    for (final a in ordered) {
      rows.add(
        StandingRow(
          team: a.team,
          seriesW: a.seriesW,
          seriesL: a.seriesL,
          gameW: a.gameW,
          gameL: a.gameL,
          tiedUnresolved: tied,
          form: a.form.length > 5 ? a.form.sublist(a.form.length - 5) : a.form,
        ),
      );
    }
  }
  return rows;
}

/// Ordena un grupo de equipos con las mismas victorias de serie. Devuelve
/// bloques en orden; un bloque de mas de un equipo es un empate sin resolver.
List<List<_Acc>> _resolve(List<_Acc> group, Map<String, _Acc> acc) {
  if (group.length == 1) return [group];

  // Duelo directo: solo entre los miembros del grupo.
  final h2h = <_Acc, (int, int)>{};
  for (final a in group) {
    var wins = 0;
    var diff = 0;
    for (final o in group) {
      if (identical(o, a)) continue;
      wins += a.h2hSeries[o.team.id] ?? 0;
      diff += a.h2hGames[o.team.id] ?? 0;
    }
    h2h[a] = (wins, diff);
  }
  final sorted = [...group]
    ..sort((x, y) {
      final byWins = h2h[y]!.$1.compareTo(h2h[x]!.$1);
      if (byWins != 0) return byWins;
      return h2h[y]!.$2.compareTo(h2h[x]!.$2);
    });
  final subgroups = _partition(sorted, (a) => h2h[a]!);

  if (subgroups.length > 1) {
    // El duelo directo ha separado algo: desempatar cada subgrupo de nuevo.
    return [for (final g in subgroups) ..._resolve(g, acc)];
  }

  // Sin progreso: porcentaje de partidas y fuerza de victoria.
  final strength = <_Acc, (double, int)>{};
  for (final a in group) {
    final played = a.gameW + a.gameL;
    var sov = 0;
    a.h2hSeries.forEach(
      (rivalId, n) => sov += n * (acc[rivalId]?.seriesW ?? 0),
    );
    strength[a] = (played == 0 ? 0.0 : a.gameW / played, sov);
  }
  final byStrength = [...group]
    ..sort((x, y) {
      final byPct = strength[y]!.$1.compareTo(strength[x]!.$1);
      if (byPct != 0) return byPct;
      return strength[y]!.$2.compareTo(strength[x]!.$2);
    });
  return _partition(byStrength, (a) => strength[a]!);
}

/// Parte una lista ya ordenada en grupos consecutivos con la misma clave.
List<List<_Acc>> _partition<K>(List<_Acc> sorted, K Function(_Acc) key) {
  final out = <List<_Acc>>[];
  K? last;
  for (final a in sorted) {
    final k = key(a);
    if (out.isNotEmpty && k == last) {
      out.last.add(a);
    } else {
      out.add([a]);
      last = k;
    }
  }
  return out;
}
