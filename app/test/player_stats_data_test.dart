import 'package:flutter_test/flutter_test.dart';

import 'package:app/features/teams/player_stats_data.dart';

void main() {
  test('calculates seasonal KDA and win rate from totals', () {
    const stats = PlayerSeasonStats(
      competition: 'LEC',
      games: 10,
      wins: 6,
      kills: 100,
      deaths: 80,
      assists: 300,
      dpm: 500,
      vspm: 1.5,
      champions: [],
    );

    expect(stats.kda, closeTo(5, 0.001));
    expect(stats.winRatePercent, closeTo(60, 0.001));
  });

  test('uses the champion sample to compute its win percentage', () {
    const stats = PlayerChampionStats(champion: 'Ahri', games: 7, wins: 4);

    expect(stats.winRatePercent, closeTo(400 / 7, 0.001));
  });

  test('calculates KDA for a champion from its totals', () {
    const stats = PlayerChampionStats(
      champion: 'Ahri',
      games: 7,
      wins: 4,
      kills: 18,
      deaths: 6,
      assists: 24,
    );

    expect(stats.kda, 7);
  });

  test('handles a season with no deaths without dividing by zero', () {
    const stats = PlayerSeasonStats(
      competition: 'LEC',
      games: 1,
      wins: 1,
      kills: 3,
      deaths: 0,
      assists: 2,
      dpm: null,
      vspm: null,
      champions: [],
    );

    expect(stats.kda, 5);
  });
}
