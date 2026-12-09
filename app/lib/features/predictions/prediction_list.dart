import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/ticker.dart';
import '../../core/widgets/error_retry.dart';
import '../preseason/preseason_data.dart';
import '../schedule/schedule_data.dart';
import 'prediction_card.dart';
import 'predictions_data.dart';

void refreshPredictionData(WidgetRef ref) {
  ref.invalidate(seriesProvider);
  ref.invalidate(myPredictionsProvider);
  ref.invalidate(myPointsProvider);
  ref.invalidate(scoringRulesProvider);
  ref.invalidate(preseasonProvider);
}

/// Lista de series pendientes con su tarjeta de prediccion. Se usa en la
/// pestana Quiniela y dentro de cada liga: la prediccion es la misma.
class PredictionList extends ConsumerWidget {
  const PredictionList({super.key, this.header = const <Widget>[]});

  /// Widgets que se muestran antes de las series.
  final List<Widget> header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(tickProvider);
    final locks = ref.watch(seriesLocksProvider);
    final series = ref.watch(seriesProvider);
    final preds = ref.watch(myPredictionsProvider);
    final rules = ref.watch(scoringRulesProvider);
    final teams = ref.watch(teamsByIdProvider);

    if (series.hasError || preds.hasError || rules.hasError) {
      return ErrorRetry(
        message: 'No se pudo cargar la quiniela.',
        onRetry: () {
          retryFromSplit(ref);
          refreshPredictionData(ref);
        },
      );
    }
    if (!series.hasValue || !preds.hasValue || !rules.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final all = series.requireValue;
    final pending = all
        .where((s) => !s.isFinished && s.teamAId != null && s.teamBId != null)
        .toList();
    final undefined = all
        .where((s) => !s.isFinished && (s.teamAId == null || s.teamBId == null))
        .length;

    final items = <Widget>[...header];

    if (pending.isEmpty) {
      items.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Text(
            'No hay series pendientes de pronosticar. Las series aparecerán '
            'aquí cuando se publique el calendario.',
          ),
        ),
      );
    }

    String? lastRound;
    for (final s in pending) {
      final round = s.roundLabel ?? 'Sin jornada';
      if (round != lastRound) {
        items.add(
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Text(
              round.toUpperCase(),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                letterSpacing: 1.5,
              ),
            ),
          ),
        );
        lastRound = round;
      }
      items.add(
        PredictionCard(
          key: ValueKey(s.id),
          series: s,
          teams: teams,
          prediction: preds.requireValue[s.id],
          rule: rules.requireValue[s.stage],
          lockAt: locks[s.id] ?? s.scheduledAt,
        ),
      );
    }

    if (undefined > 0) {
      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            '$undefined series aparecerán cuando se conozcan los cruces.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        refreshPredictionData(ref);
        await ref.read(seriesProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: items,
      ),
    );
  }
}
