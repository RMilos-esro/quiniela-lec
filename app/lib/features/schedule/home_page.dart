import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import 'schedule_data.dart';
import 'series_tile.dart';

/// Pestana Inicio: proximas series, ultimos resultados y clasificacion.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seriesAsync = ref.watch(seriesProvider);
    final standings = ref.watch(standingsProvider);
    final teams = ref.watch(teamsByIdProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inicio'),
        actions: const [ProfileAction()],
      ),
      body: seriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: 'No se pudo cargar el calendario.',
          onRetry: () => retryFromSplit(ref),
        ),
        data: (all) {
          final upcoming = all.where((s) => !s.isFinished).take(5).toList();
          final results = all
              .where((s) => s.isFinished)
              .toList()
              .reversed
              .take(5)
              .toList();

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(seriesProvider);
              ref.invalidate(standingsProvider);
              await ref.read(seriesProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (all.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'El calendario aún no está cargado. Aparecerá aquí en '
                        'cuanto Riot lo publique.',
                      ),
                    ),
                  )
                else ...[
                  const _SectionTitle('Próximas series'),
                  if (upcoming.isEmpty)
                    const Text('No quedan series pendientes.')
                  else
                    for (final s in upcoming)
                      SeriesTile(series: s, teams: teams),
                  if (results.isNotEmpty) ...[
                    const _SectionTitle('Últimos resultados'),
                    for (final s in results)
                      SeriesTile(series: s, teams: teams),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => context.go('/calendario'),
                      icon: const Icon(Icons.calendar_month),
                      label: const Text('Ver calendario completo'),
                    ),
                  ),
                ],
                const _SectionTitle('Clasificación'),
                standings.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (error, stack) =>
                      const Text('No se pudo cargar la clasificación.'),
                  data: (rows) => _StandingsCard(rows: rows),
                ),
                const SizedBox(height: 8),
                Text(
                  'Los $kPlayoffSlots primeros llegan a playoffs. Desempate aproximado: '
                  'duelo directo, partidas y fuerza de victoria. Un * indica un '
                  'empate que estos datos no pueden resolver; lo decide Riot '
                  '(por ejemplo, con el tiempo de victoria o un partido de '
                  'desempate).',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _StandingsCard extends StatelessWidget {
  const _StandingsCard({required this.rows});

  final List<StandingRow> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Sin ninguna serie jugada no hay clasificados que resaltar.
    final started = rows.any((r) => r.seriesW + r.seriesL > 0);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: started && i < kPlayoffSlots
                        ? scheme.primary
                        : Colors.transparent,
                    width: 4,
                  ),
                ),
              ),
              child: ListTile(
                dense: true,
                leading: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 20, child: Text('${i + 1}')),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: AssetPic(rows[i].team.logoAsset),
                    ),
                  ],
                ),
                title: Text(rows[i].team.name),
                trailing: Text(
                  '${rows[i].seriesW}-${rows[i].seriesL}  '
                  '(${rows[i].gameDiff >= 0 ? '+' : ''}${rows[i].gameDiff})'
                  '${rows[i].tiedUnresolved ? ' *' : ''}',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
