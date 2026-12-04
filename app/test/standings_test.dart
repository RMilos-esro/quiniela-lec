import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/painting.dart';
import 'package:app/features/schedule/series_model.dart';
import 'package:app/features/schedule/standings.dart';
import 'package:app/features/teams/team.dart';

Team team(String name) => Team(
  id: name,
  name: name,
  shortName: name,
  logoAsset: '',
  color: const Color(0xFF3A4660),
);

/// Serie de liga regular ya terminada (por defecto).
Series series(
  String a,
  String b,
  int sa,
  int sb, {
  bool finished = true,
  String stage = 'regular',
  int bestOf = 3,
}) => Series(
  id: '$a-$b-$sa-$sb-${finished ? 'f' : 's'}-$stage',
  stage: stage,
  roundLabel: null,
  bestOf: bestOf,
  scheduledAt: DateTime.utc(2027, 1, 15),
  status: finished ? 'finished' : 'scheduled',
  teamAId: a,
  teamBId: b,
  scoreA: finished ? sa : null,
  scoreB: finished ? sb : null,
);

List<String> order(List<StandingRow> rows) => [
  for (final r in rows) r.team.name,
];

void main() {
  final abc = [team('A'), team('B'), team('C')];

  group('computeStandings', () {
    test(
      'sin series: todos a cero, orden alfabetico y sin empates marcados',
      () {
        final rows = computeStandings([], [team('C'), team('A'), team('B')]);
        expect(order(rows), ['A', 'B', 'C']);
        expect(rows.every((r) => r.seriesW == 0 && r.seriesL == 0), isTrue);
        expect(rows.any((r) => r.tiedUnresolved), isFalse);
      },
    );

    test('ordena por series ganadas', () {
      final rows = computeStandings([
        series('A', 'B', 2, 0),
        series('A', 'C', 2, 1),
        series('B', 'C', 2, 0),
      ], abc);
      expect(order(rows), ['A', 'B', 'C']);
      expect(rows[0].seriesW, 2);
      expect(rows[0].gameW, 4);
      expect(rows[0].gameL, 1);
      expect(rows[0].gameDiff, 3);
    });

    test('conserva las últimas cinco series en orden cronológico', () {
      final rows = computeStandings(
        [
          series('A', 'B', 2, 1),
          series('A', 'B', 1, 2),
          series('A', 'B', 2, 0),
          series('A', 'B', 1, 2),
          series('A', 'B', 2, 1),
          series('A', 'B', 2, 0),
          series('A', 'B', 0, 2),
        ],
        [team('A'), team('B')],
      );

      expect(rows.singleWhere((row) => row.team.id == 'A').form, [
        true,
        false,
        true,
        true,
        false,
      ]);
      expect(rows.singleWhere((row) => row.team.id == 'B').form, [
        false,
        true,
        false,
        false,
        true,
      ]);
    });

    test('el duelo directo desempata a dos equipos con las mismas series', () {
      // B y C ganan una serie cada uno; B gano a C.
      final rows = computeStandings(
        [
          series('A', 'B', 2, 0),
          series('B', 'C', 2, 0),
          series('C', 'D', 2, 0),
          series('A', 'D', 2, 0),
        ],
        [...abc, team('D')],
      );
      expect(rows[0].team.name, 'A');
      expect(order(rows).indexOf('B') < order(rows).indexOf('C'), isTrue);
    });

    test('ciclo 1-1-1: decide la diferencia de partidas del duelo directo', () {
      final rows = computeStandings([
        series('A', 'B', 2, 0),
        series('B', 'C', 2, 1),
        series('C', 'A', 2, 0),
      ], abc);
      // diferencias: C +1, A 0, B -1
      expect(order(rows), ['C', 'A', 'B']);
      expect(rows.any((r) => r.tiedUnresolved), isFalse);
    });

    test('si el duelo directo no separa, decide el porcentaje de partidas', () {
      final rows = computeStandings(
        [
          series('A', 'B', 2, 0),
          series('B', 'C', 2, 0),
          series('C', 'A', 2, 0),
          series('X', 'A', 2, 0), // A pierde 0-2 contra un tercero
          series('X', 'B', 2, 1), // B pierde 1-2
          series('X', 'D', 2, 0),
        ],
        [...abc, team('X'), team('D')],
      );
      expect(order(rows).take(4).toList(), ['X', 'C', 'B', 'A']);
    });

    test(
      'ganar dos veces al mismo rival cuenta dos veces en la fuerza de victoria',
      () {
        final rows = computeStandings(
          [
            series('Zeta', 'X', 2, 0),
            series('Zeta', 'X', 2, 0),
            series('Alpha', 'Y', 2, 0),
            series('Alpha', 'Z', 2, 0),
            series('X', 'P', 2, 0), // X: 1 victoria
            series('Y', 'Q', 2, 0), // Y: 1 victoria, Z: 0
          ],
          [
            for (final n in ['Zeta', 'Alpha', 'X', 'Y', 'Z', 'P', 'Q']) team(n),
          ],
        );
        // Zeta y Alpha: 2 series, 100% de partidas, sin duelo directo.
        // fuerza: Zeta = 2 x 1 = 2; Alpha = 1 + 0 = 1. Alfabeticamente iria Alpha.
        expect(order(rows).take(2).toList(), ['Zeta', 'Alpha']);
      },
    );

    test(
      'empate irresoluble: se marca solo al acabar la liga y dentro de playoffs',
      () {
        final done = [series('A', 'B', 2, 0), series('B', 'A', 2, 0)];
        final rows = computeStandings(done, [team('A'), team('B')]);
        expect(order(rows), ['A', 'B']); // alfabetico
        expect(rows.every((r) => r.tiedUnresolved), isTrue);

        // con un solo puesto de playoffs, el empate de los puestos 1-2 sigue
        // afectando al corte; con 0 puestos ya no importa.
        expect(
          computeStandings(done, [
            team('A'),
            team('B'),
          ], playoffSlots: 0).any((r) => r.tiedUnresolved),
          isFalse,
        );

        // liga sin terminar: no se marca nada
        final pending = [...done, series('A', 'B', 0, 0, finished: false)];
        expect(
          computeStandings(pending, [
            team('A'),
            team('B'),
          ]).any((r) => r.tiedUnresolved),
          isFalse,
        );
      },
    );

    test('un empate por debajo del corte de playoffs no se marca', () {
      final rows = computeStandings(
        [
          series('A', 'D', 2, 0),
          series('A', 'D', 2, 1),
          series('B', 'C', 2, 0),
          series('C', 'B', 2, 0),
        ],
        [team('A'), team('B'), team('C'), team('D')],
        playoffSlots: 1,
      );
      // A es 1o sin empate; B y C empatan en los puestos 2-3 (fuera del corte)
      expect(rows[0].team.name, 'A');
      expect(rows.any((r) => r.tiedUnresolved), isFalse);
    });

    test('ignora playoffs, series sin terminar y equipos desconocidos', () {
      final rows = computeStandings(
        [
          series('A', 'B', 2, 0, stage: 'playoffs', bestOf: 5),
          series('A', 'B', 2, 0, finished: false),
          series('A', 'ZZZ', 2, 0),
        ],
        [team('A'), team('B')],
      );
      expect(rows.every((r) => r.seriesW == 0 && r.seriesL == 0), isTrue);
    });

    test('el resultado no depende del orden de entrada', () {
      final data = [
        series('A', 'B', 2, 0),
        series('B', 'C', 2, 1),
        series('C', 'A', 2, 0),
        series('A', 'D', 2, 1),
      ];
      final teams = [...abc, team('D')];
      final a = order(computeStandings(data, teams));
      final b = order(
        computeStandings(data.reversed.toList(), teams.reversed.toList()),
      );
      expect(a, b);
    });
  });
}
