import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/date_format.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/keep_alive.dart';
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
            KeepAliveTab(
              child: PredictionList(header: [_PointsCard(), _PreseasonCard()]),
            ),
            _HistoryTab(),
          ],
        ),
      ),
    );
  }
}

class _PointsCard extends ConsumerWidget {
  const _PointsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref
        .watch(myPointsProvider)
        .when(
          data: (p) => p.total,
          loading: () => null,
          error: (error, stack) => null,
        );
    return Card(
      child: ListTile(
        leading: const Icon(Icons.stars),
        title: const Text('Tus puntos'),
        trailing: Text(
          total?.toString() ?? '…',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
    );
  }
}

class _PreseasonCard extends ConsumerWidget {
  const _PreseasonCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final split = ref.watch(currentSplitProvider);
    final picks = ref.watch(preseasonProvider);

    final subtitle = split.when(
      data: (s) => 'Cierra el ${formatDateTimeEs(s.startsAt)}',
      loading: () => 'Cargando…',
      error: (error, stack) => 'No se pudo cargar',
    );
    final saved = picks.when(
      data: (p) => p != null,
      loading: () => false,
      error: (error, stack) => false,
    );

    return Card(
      child: ListTile(
        leading: const Icon(Icons.emoji_events),
        title: const Text('Pretemporada'),
        subtitle: Text('Campeón y 6 equipos de playoffs\n$subtitle'),
        isThreeLine: true,
        trailing: Chip(label: Text(saved ? 'Guardada' : 'Pendiente')),
        onTap: () => context.go('/quiniela/pretemporada'),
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
        onRetry: () {
          retryFromSplit(ref);
          refreshPredictionData(ref);
        },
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
    final bySeries = points.when(
      data: (p) => p.bySeries,
      loading: () => <String, int>{},
      error: (error, stack) => <String, int>{},
    );

    return RefreshIndicator(
      onRefresh: () async {
        refreshPredictionData(ref);
        await ref.read(seriesProvider.future);
      },
      child: finished.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: const [
                Text(
                  'Aún no hay series terminadas. Aquí verás tus aciertos '
                  'y los puntos de cada serie.',
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                for (final s in finished)
                  _HistoryTile(
                    series: s,
                    teams: teams,
                    prediction: preds.requireValue[s.id],
                    points: points.hasValue ? (bySeries[s.id] ?? 0) : null,
                  ),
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
  final int? points;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final a = teams[series.teamAId]?.shortName ?? '?';
    final b = teams[series.teamBId]?.shortName ?? '?';
    final p = prediction;
    final pending = p != null && points == null; // puntos aun sin cargar
    final hit = (points ?? 0) > 0;

    final pick = p == null
        ? 'Sin predicción'
        : 'Tu predicción: ${teams[p.winnerId]?.shortName ?? '?'} '
              '${series.winsNeeded}-${p.loserWins}';

    return Card(
      child: ListTile(
        leading: Icon(
          p == null
              ? Icons.remove_circle_outline
              : pending
              ? Icons.hourglass_empty
              : hit
              ? Icons.check_circle
              : Icons.cancel_outlined,
          color: hit ? scheme.primary : scheme.outline,
        ),
        title: Text('$a ${series.scoreA}-${series.scoreB} $b'),
        subtitle: Text(pick),
        trailing: p == null || pending
            ? null
            : Chip(
                label: Text(hit ? '+$points' : '0'),
                backgroundColor: hit ? scheme.primaryContainer : null,
              ),
      ),
    );
  }
}
