import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';
import '../teams/teams_data.dart';
import 'series_model.dart';
import 'standings.dart';

// Los modelos y la clasificacion viven en ficheros sin dependencias de Flutter
// (se pueden probar con tests puros); se reexportan para no tocar los imports.
export 'series_model.dart';
export 'standings.dart';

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
      .order('scheduled_at', ascending: true);
  return [for (final r in rows) Series.fromJson(r)];
});

/// Hora de cierre de las predicciones de cada serie (ver computeSeriesLocks).
final seriesLocksProvider = Provider<Map<String, DateTime>>(
  (ref) =>
      computeSeriesLocks(ref.watch(seriesProvider).value ?? const <Series>[]),
);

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
