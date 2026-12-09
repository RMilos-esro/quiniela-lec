import 'package:flutter_test/flutter_test.dart';
import 'package:app/features/schedule/series_model.dart';

Series _s(String id, String stage, String? round, String at) => Series(
  id: id,
  stage: stage,
  roundLabel: round,
  bestOf: 3,
  scheduledAt: DateTime.parse(at),
  status: 'scheduled',
  teamAId: 'a',
  teamBId: 'b',
  scoreA: null,
  scoreB: null,
);

void main() {
  test(
    'liga regular cierra en el primer partido de la jornada; playoffs por serie',
    () {
      final locks = computeSeriesLocks([
        _s('1', 'regular', 'Semana 1', '2027-01-15T17:00:00Z'),
        _s('2', 'regular', 'Semana 1', '2027-01-18T19:15:00Z'),
        _s('3', 'regular', 'Semana 2', '2027-01-21T17:00:00Z'),
        _s('4', 'playoffs', 'Ronda 1', '2027-02-20T17:00:00Z'),
        _s('5', 'playoffs', 'Ronda 1', '2027-02-21T17:00:00Z'),
      ]);

      expect(locks['2'], DateTime.parse('2027-01-15T17:00:00Z'));
      expect(locks['3'], DateTime.parse('2027-01-21T17:00:00Z'));
      expect(locks['5'], DateTime.parse('2027-02-21T17:00:00Z'));
    },
  );
}
