import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import '../preseason/preseason_data.dart';
import '../schedule/schedule_data.dart';
import '../teams/teams_data.dart';
import 'prediction_list.dart';
import 'predictions_data.dart';

/// Pestana Quiniela: pronosticar series y ver mis resultados.
class QuinielaPage extends StatelessWidget {
  const QuinielaPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Quiniela'),
          actions: const [ProfileAction()],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Pronosticar'),
              Tab(text: 'Mis resultados'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            PredictionList(header: [_TopStrip()]),
            _HistoryTab(),
          ],
        ),
      ),
    );
  }
}

TextStyle? _label(BuildContext context) {
  final theme = Theme.of(context);
  return theme.textTheme.labelSmall?.copyWith(
    color: theme.colorScheme.onSurfaceVariant,
    letterSpacing: 1,
  );
}

/// Franja compacta: mis puntos y estado de la pretemporada.
class _TopStrip extends ConsumerWidget {
  const _TopStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final total = ref
        .watch(myPointsProvider)
        .when<int?>(
          data: (p) => p.total,
          loading: () => null,
          error: (error, stack) => null,
        );
    final starts = ref
        .watch(currentSplitProvider)
        .when<DateTime?>(
          data: (s) => s.startsAt,
          loading: () => null,
          error: (error, stack) => null,
        );
    final saved = ref
        .watch(preseasonProvider)
        .when(
          data: (p) => p != null,
          loading: () => false,
          error: (error, stack) => false,
        );

    final locked = starts != null && !DateTime.now().isBefore(starts);
    final (status, color) = saved
        ? ('GUARDADA', AppColors.hit)
        : locked
        ? ('SIN ELECCIÓN', AppColors.miss)
        : ('PENDIENTE', AppColors.warn);
    final sub = starts == null
        ? ''
        : locked
        ? 'Cerrada'
        : 'Cierra ${formatRemaining(starts.difference(DateTime.now()))}';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('PUNTOS', style: _label(context)),
                  Text(
                    total?.toString() ?? '…',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: InkWell(
                onTap: () => context.go('/quiniela/pretemporada'),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(Icons.emoji_events, color: color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('PRETEMPORADA', style: _label(context)),
                            Text(
                              status,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: color,
                              ),
                            ),
                            if (sub.isNotEmpty)
                              Text(
                                sub,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTab extends ConsumerWidget {
  const _HistoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final series = ref.watch(seriesProvider);
    final preds = ref.watch(myPredictionsProvider);
    final points = ref.watch(myPointsProvider);
    final teams = ref.watch(teamsByIdProvider);

    if (series.hasError || preds.hasError) {
      return ErrorRetry(
        message: 'No se pudo cargar tu historial.',
        onRetry: () => refreshPredictionData(ref),
      );
    }
    if (!series.hasValue || !preds.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final finished = series.requireValue
        .where((s) => s.isFinished)
        .toList()
        .reversed
        .toList();
    final myPreds = preds.requireValue;
    final bySeries = points.when(
      data: (p) => p.bySeries,
      loading: () => <String, int>{},
      error: (error, stack) => <String, int>{},
    );
    final total = points.when<int?>(
      data: (p) => p.total,
      loading: () => null,
      error: (error, stack) => null,
    );

    var predicted = 0;
    var hits = 0;
    var exacts = 0;
    for (final s in finished) {
      final p = myPreds[s.id];
      if (p == null) continue;
      predicted++;
      final sa = s.scoreA ?? 0;
      final sb = s.scoreB ?? 0;
      if (p.winnerId == (sa > sb ? s.teamAId : s.teamBId)) {
        hits++;
        if (p.loserWins == (sa < sb ? sa : sb)) exacts++;
      }
    }

    return RefreshIndicator(
      onRefresh: () async {
        refreshPredictionData(ref);
        await ref.read(seriesProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              child: Row(
                children: [
                  _SummaryStat(
                    'PUNTOS',
                    total?.toString() ?? '…',
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  _SummaryStat('ACIERTOS', '$hits/$predicted'),
                  _SummaryStat(
                    '% ACIERTO',
                    predicted == 0
                        ? '—'
                        : '${(hits * 100 / predicted).round()}%',
                  ),
                  _SummaryStat('EXACTOS', '$exacts'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (finished.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Aún no hay series terminadas. Aquí verás tus aciertos '
                'y los puntos de cada serie.',
              ),
            )
          else
            for (final s in finished)
              _HistoryTile(
                series: s,
                teams: teams,
                prediction: myPreds[s.id],
                points: bySeries[s.id] ?? 0,
              ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(color: color),
          ),
          Text(label, style: _label(context)),
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.series,
    required this.teams,
    required this.prediction,
    required this.points,
  });

  final Series series;
  final Map<String, Team> teams;
  final Prediction? prediction;
  final int points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final a = teams[series.teamAId];
    final b = teams[series.teamBId];
    final sa = series.scoreA ?? 0;
    final sb = series.scoreB ?? 0;
    final winnerId = sa > sb ? series.teamAId : series.teamBId;
    final p = prediction;
    final hit = p != null && p.winnerId == winnerId;
    final exact = hit && p.loserWins == (sa < sb ? sa : sb);

    final pick = p == null
        ? 'Sin predicción'
        : 'Tu predicción: ${teams[p.winnerId]?.shortName ?? '?'} '
              '${series.winsNeeded}-${p.loserWins}';

    final Widget mark;
    if (p == null) {
      mark = Text(
        '—',
        style: theme.textTheme.headlineSmall?.copyWith(color: AppColors.miss),
      );
    } else if (hit) {
      mark = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            exact ? Icons.stars : Icons.check_circle,
            size: 20,
            color: AppColors.hit,
          ),
          const SizedBox(width: 6),
          Text(
            '+$points',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: AppColors.hit,
            ),
          ),
        ],
      );
    } else {
      mark = Text(
        '0',
        style: theme.textTheme.headlineSmall?.copyWith(color: AppColors.miss),
      );
    }

    Widget logo(Team? t) =>
        SizedBox(width: 24, height: 24, child: AssetPic(t?.logoAsset));

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: hit ? AppColors.hit : scheme.outlineVariant,
              width: 4,
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (series.roundLabel != null)
                    Text(
                      series.roundLabel!.toUpperCase(),
                      style: _label(context),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      logo(a),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          a?.shortName ?? '?',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          '$sa – $sb',
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          b?.shortName ?? '?',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 6),
                      logo(b),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pick,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            mark,
          ],
        ),
      ),
    );
  }
}
