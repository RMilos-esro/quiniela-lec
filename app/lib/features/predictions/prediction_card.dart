import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/db_errors.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/ticker.dart';
import '../../core/widgets/asset_image.dart';
import '../schedule/schedule_data.dart';
import '../teams/teams_data.dart';
import 'predictions_data.dart';

/// Tarjeta para pronosticar una serie (ganador + marcador).
///
/// No depende de la pantalla donde se coloque: hoy vive en la pestana
/// Quiniela y mas adelante podra usarse tal cual dentro de cada liga, porque
/// la prediccion es una sola por serie y cuenta en todas tus ligas.
class PredictionCard extends ConsumerStatefulWidget {
  const PredictionCard({
    super.key,
    required this.series,
    required this.teams,
    required this.prediction,
    required this.rule,
  });

  final Series series;
  final Map<String, Team> teams;
  final Prediction? prediction;
  final ScoringRule? rule;

  @override
  ConsumerState<PredictionCard> createState() => _PredictionCardState();
}

class _PredictionCardState extends ConsumerState<PredictionCard>
    with AutomaticKeepAliveClientMixin {
  String? _winner;
  int? _loserWins;
  bool _saving = false;

  // Conserva lo elegido aunque la tarjeta salga de pantalla al desplazarse
  // o se cambie de pestana antes de guardar.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _winner = widget.prediction?.winnerId;
    _loserWins = widget.prediction?.loserWins;
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _saving = true);
    try {
      final client = ref.read(supabaseClientProvider);
      await client.from('predictions').upsert({
        'user_id': client.auth.currentUser?.id,
        'series_id': widget.series.id,
        'predicted_winner_id': _winner,
        'predicted_loser_wins': _loserWins,
      }, onConflict: 'user_id,series_id');
      container.invalidate(myPredictionsProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Predicción guardada.')),
      );
    } on PostgrestException catch (e) {
      final closed =
          e.code == DbError.predictionsClosed || e.message.contains('cerradas');
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            closed
                ? 'Esta serie ya ha empezado: las predicciones están cerradas.'
                : 'No se pudo guardar: ${e.message}',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo guardar. Inténtalo de nuevo.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // AutomaticKeepAliveClientMixin
    ref.watch(tickProvider); // el cierre y la cuenta atras se actualizan solos
    final s = widget.series;
    final theme = Theme.of(context);
    final a = widget.teams[s.teamAId];
    final b = widget.teams[s.teamBId];
    if (a == null || b == null) return const SizedBox.shrink();

    final need = s.winsNeeded;
    final saved = widget.prediction;
    final locked =
        !DateTime.now().isBefore(s.scheduledAt) || s.status != 'scheduled';
    final dirty = _winner != saved?.winnerId || _loserWins != saved?.loserWins;
    final canSave = !locked &&
        !_saving &&
        _winner != null &&
        _loserWins != null &&
        dirty;

    final remaining = formatRemaining(s.scheduledAt.difference(DateTime.now()));
    final String status;
    if (locked) {
      status = saved == null
          ? 'Cerrada · sin predicción'
          : 'Cerrada · predicción guardada';
    } else if (saved != null && !dirty) {
      status = 'Guardada · cierra $remaining';
    } else {
      status = 'Cierra $remaining';
    }

    final rule = widget.rule;
    final info = [
      if (s.roundLabel != null) s.roundLabel!,
      'Bo${s.bestOf}',
      formatDateTimeEs(s.scheduledAt),
    ].join(' · ');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              info,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _TeamButton(
                    team: a,
                    selected: _winner == a.id,
                    enabled: !locked,
                    onTap: () => setState(() => _winner = a.id),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _TeamButton(
                    team: b,
                    selected: _winner == b.id,
                    enabled: !locked,
                    onTap: () => setState(() => _winner = b.id),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Marcador', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (var l = 0; l < need; l++)
                  ChoiceChip(
                    label: Text('$need-$l'),
                    selected: _loserWins == l,
                    onSelected: locked || _winner == null
                        ? null
                        : (_) => setState(() => _loserWins = l),
                  ),
              ],
            ),
            if (rule != null) ...[
              const SizedBox(height: 8),
              Text(
                'Ganador +${rule.winnerPoints} · marcador exacto '
                '+${rule.exactScorePoints}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text(status, style: theme.textTheme.bodySmall)),
                FilledButton(
                  onPressed: canSave ? _save : null,
                  child: Text(_saving ? 'Guardando…' : 'Guardar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamButton extends StatelessWidget {
  const _TeamButton({
    required this.team,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final Team team;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerHighest,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? scheme.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              SizedBox(width: 48, height: 48, child: AssetPic(team.logoAsset)),
              const SizedBox(height: 6),
              Text(
                team.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
