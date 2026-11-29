import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import 'schedule_data.dart';
import 'series_tile.dart';

/// Calendario completo agrupado por jornada.
class SchedulePage extends ConsumerWidget {
  const SchedulePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seriesAsync = ref.watch(seriesProvider);
    final teams = ref.watch(teamsByIdProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendario'),
        actions: const [ProfileAction()],
      ),
      body: seriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: 'No se pudo cargar el calendario.',
          onRetry: () => ref.invalidate(seriesProvider),
        ),
        data: (all) {
          if (all.isEmpty) {
            return const Center(child: Text('Todavía no hay series cargadas.'));
          }
          final groups = <String, List<Series>>{};
          for (final s in all) {
            groups.putIfAbsent(s.roundLabel ?? 'Sin jornada', () => []).add(s);
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final entry in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 8),
                  child: Text(
                    entry.key,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final s in entry.value) SeriesTile(series: s, teams: teams),
              ],
            ],
          );
        },
      ),
    );
  }
}
