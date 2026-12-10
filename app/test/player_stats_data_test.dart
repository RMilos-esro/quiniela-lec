import 'package:flutter_test/flutter_test.dart';

import 'package:app/features/teams/player_stats_data.dart';

void main() {
  test('calculates seasonal KDA and win rate from totals', () {
    const stats = PlayerSeasonStats(
      season: 2026,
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
    expect(stats.key, '2026|LEC');
  });

  test('uses the champion sample to compute its win percentage', () {
    const stats = PlayerChampionStats(champion: 'Ahri', games: 7, wins: 4);

    expect(stats.winRatePercent, closeTo(400 / 7, 0.001));
  });

  test('sorts champions by win rate in either direction', () {
    const champions = [
      PlayerChampionStats(champion: 'Ahri', games: 10, wins: 5),
      PlayerChampionStats(champion: 'Garen', games: 2, wins: 0),
      PlayerChampionStats(champion: 'Zed', games: 5, wins: 4),
    ];

    final ascending = sortPlayerChampionStats(
      champions,
      sortBy: PlayerChampionSortOption.winRate,
      ascending: true,
    );
    final descending = sortPlayerChampionStats(
      champions,
      sortBy: PlayerChampionSortOption.winRate,
      ascending: false,
    );

    expect(ascending.map((champion) => champion.champion), [
      'Garen',
      'Ahri',
      'Zed',
    ]);
    expect(descending.map((champion) => champion.champion), [
      'Zed',
      'Ahri',
      'Garen',
    ]);
  });

  test('sorts champions by pick count in either direction', () {
    const champions = [
      PlayerChampionStats(champion: 'Ahri', games: 10, wins: 5),
      PlayerChampionStats(champion: 'Garen', games: 2, wins: 0),
      PlayerChampionStats(champion: 'Zed', games: 5, wins: 4),
    ];

    final ascending = sortPlayerChampionStats(
      champions,
      sortBy: PlayerChampionSortOption.games,
      ascending: true,
    );
    final descending = sortPlayerChampionStats(
      champions,
      sortBy: PlayerChampionSortOption.games,
      ascending: false,
    );

    expect(ascending.map((champion) => champion.champion), [
      'Garen',
      'Zed',
      'Ahri',
    ]);
    expect(descending.map((champion) => champion.champion), [
      'Ahri',
      'Zed',
      'Garen',
    ]);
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
      season: 2026,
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
