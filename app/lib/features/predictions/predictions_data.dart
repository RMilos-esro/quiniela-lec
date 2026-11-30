import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';
import '../auth/auth_providers.dart';
import '../teams/teams_data.dart';

class Prediction {
  const Prediction({
    required this.seriesId,
    required this.winnerId,
    required this.loserWins,
  });

  final String seriesId;
  final String winnerId;

  /// Partidas que gana el perdedor (0 o 1 en Bo3; 0, 1 o 2 en Bo5).
  final int loserWins;
}

class ScoringRule {
  const ScoringRule({
    required this.winnerPoints,
    required this.exactScorePoints,
  });

  final int winnerPoints;
  final int exactScorePoints;
}

class MyPoints {
  const MyPoints({required this.total, required this.bySeries});

  /// Puntos totales del split (series y pretemporada).
  final int total;

  /// Puntos ganados en cada serie, por id de serie.
  final Map<String, int> bySeries;
}

/// Puntos por tipo de serie ('regular', 'playoffs').
final scoringRulesProvider = FutureProvider<Map<String, ScoringRule>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final rows = await client
      .from('scoring_rules')
      .select('stage, winner_points, exact_score_points');
  return {
    for (final r in rows)
      r['stage'] as String: ScoringRule(
        winnerPoints: (r['winner_points'] as num).toInt(),
        exactScorePoints: (r['exact_score_points'] as num).toInt(),
      ),
  };
});

/// Mis predicciones, por id de serie.
final myPredictionsProvider = FutureProvider<Map<String, Prediction>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) return {};
  final rows = await client
      .from('predictions')
      .select('series_id, predicted_winner_id, predicted_loser_wins')
      .eq('user_id', uid);
  return {
    for (final r in rows)
      r['series_id'] as String: Prediction(
        seriesId: r['series_id'] as String,
        winnerId: r['predicted_winner_id'] as String,
        loserWins: (r['predicted_loser_wins'] as num).toInt(),
      ),
  };
});

/// Mis puntos del split actual (la base de datos solo me devuelve los mios).
final myPointsProvider = FutureProvider<MyPoints>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final split = await ref.watch(currentSplitProvider.future);
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) return const MyPoints(total: 0, bySeries: {});

  final rows = await client
      .from('point_events')
      .select('ref_key, points')
      .eq('split_id', split.id)
      .eq('user_id', uid);

  var total = 0;
  final bySeries = <String, int>{};
  for (final r in rows) {
    final points = (r['points'] as num).toInt();
    total += points;
    final key = r['ref_key'] as String;
    if (key.startsWith('series:')) {
      final seriesId = key.split(':')[1];
      bySeries[seriesId] = (bySeries[seriesId] ?? 0) + points;
    }
  }
  return MyPoints(total: total, bySeries: bySeries);
});
