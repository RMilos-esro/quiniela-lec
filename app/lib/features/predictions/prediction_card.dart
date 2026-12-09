import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../core/widgets/asset_image.dart';
import '../schedule/schedule_data.dart';
import '../teams/teams_data.dart';
import 'predictions_data.dart';

/// Tarjeta para pronosticar una serie (ganador + marcador).
///
/// No depende de la pantalla donde se coloque: vive en la pestana Quiniela y
/// dentro de cada liga, porque la prediccion es una sola por serie.
class PredictionCard extends ConsumerStatefulWidget {
  const PredictionCard({
    super.key,
    required this.series,
    required this.teams,
    required this.prediction,
    required this.rule,
    required this.lockAt,
  });

  final Series series;
  final Map<String, Team> teams;
  final Prediction? prediction;
  final ScoringRule? rule;
  final DateTime lockAt;

  @override
  ConsumerState<PredictionCard> createState() => _PredictionCardState();
}

class _PredictionCardState extends ConsumerState<PredictionCard> {
  String? _winner;
  int? _loserWins;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _winner = widget.prediction?.winnerId;
    _loserWins = widget.prediction?.loserWins;
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final client = ref.read(supabaseClientProvider);
      await client.from('predictions').upsert({
        'user_id': client.auth.currentUser!.id,
        'series_id': widget.series.id,
        'predicted_winner_id': _winner,
        'predicted_loser_wins': _loserWins,
      }, onConflict: 'user_id,series_id');
      ref.invalidate(myPredictionsProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Predicción guardada.')),
      );
    } on PostgrestException catch (e) {
      final closed = e.message.contains('cerradas');
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            closed
                ? 'Esta jornada ya ha cerrado: las predicciones están cerradas.'
                : 'No se pudo guardar: ${e.message}',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar. Inténtalo de nuevo.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.series;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final a = widget.teams[s.teamAId];
    final b = widget.teams[s.teamBId];
    if (a == null || b == null) return const SizedBox.shrink();

    final need = s.winsNeeded;
    final saved = widget.prediction;
    final locked =
        !DateTime.now().isBefore(widget.lockAt) || s.status != 'scheduled';
    final dirty = _winner != saved?.winnerId || _loserWins != saved?.loserWins;
    final canSave =
        !locked && !_saving && _winner != null && _loserWins != null && dirty;

    final left = widget.lockAt.difference(DateTime.now());
    final remaining = formatRemaining(left);
    final tail = widget.lockAt != s.scheduledAt ? ' · inicio de jornada' : '';
    final String status;
    final Color statusColor;
    final IconData statusIcon;
    if (locked) {
      status = saved == null
          ? 'Cerrada · sin predicción'
          : 'Cerrada · predicción guardada';
      statusColor = AppColors.miss;
      statusIcon = Icons.lock_outline;
    } else if (saved != null && !dirty) {
      status = 'Guardada · cierra $remaining$tail';
      statusColor = AppColors.hit;
      statusIcon = Icons.check_circle_outline;
    } else {
      status = 'Cierra $remaining$tail';
      statusColor = left < const Duration(hours: 3) ? AppColors.warn : muted;
      statusIcon = Icons.schedule;
    }

    final rule = widget.rule;
    final info = [
      if (s.roundLabel != null) s.roundLabel!,
      'Bo${s.bestOf}',
      formatDateTimeEs(s.scheduledAt),
    ].join(' · ');

    Widget team(Team t) => _Choice(
      accent: t.color,
      selected: _winner == t.id,
      dimmed: _winner != null && _winner != t.id,
      enabled: !locked,
      onTap: () => setState(() => _winner = t.id),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            SizedBox(width: 56, height: 56, child: AssetPic(t.logoAsset)),
            const SizedBox(height: 6),
            Text(
              t.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    info.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: muted,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                if (rule != null)
                  Text(
                    'HASTA +${rule.winnerPoints + rule.exactScorePoints}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: team(a)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'VS',
                    style: theme.textTheme.titleMedium?.copyWith(color: muted),
                  ),
                ),
                Expanded(child: team(b)),
              ],
            ),
            if (_winner != null) ...[
              const SizedBox(height: 16),
              Text(
                rule == null
                    ? 'MARCADOR'
                    : 'MARCADOR · ganador +${rule.winnerPoints}, '
                          'exacto +${rule.exactScorePoints}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: muted,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var l = 0; l < need; l++) ...[
                    if (l > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _Choice(
                        selected: _loserWins == l,
                        enabled: !locked,
                        onTap: () => setState(() => _loserWins = l),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Center(
                            child: Text(
                              '$need – $l',
                              style: theme.textTheme.headlineSmall,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(statusIcon, size: 16, color: statusColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    status,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: statusColor,
                    ),
                  ),
                ),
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

/// Casilla elegible: la usan los dos equipos y los botones de marcador.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.selected,
    required this.enabled,
    required this.onTap,
    required this.child,
    this.dimmed = false,
    this.accent,
  });

  final bool selected;
  final bool enabled;
  final bool dimmed;
  final VoidCallback onTap;
  final Widget child;
  final Color? accent;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = accent ?? scheme.primary;
    return Opacity(
      opacity: dimmed ? 0.45 : 1,
      child: Material(
        color: selected
            ? c.withValues(alpha: 0.18)
            : scheme.surfaceContainerHigh,
        clipBehavior: Clip.antiAlias,
        shape: AppTheme.cut(
          10,
          side: BorderSide(
            color: selected ? c : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(onTap: enabled ? onTap : null, child: child),
      ),
    );
  }
}
