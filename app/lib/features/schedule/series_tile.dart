import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../core/widgets/asset_image.dart';
import '../teams/teams_data.dart';
import 'schedule_data.dart';

/// Tarjeta de una serie: los dos equipos, y la hora o el marcador.
/// El ganador va en claro y el perdedor atenuado.
class SeriesTile extends StatelessWidget {
  const SeriesTile({
    super.key,
    required this.series,
    required this.teams,
    this.onTap,
  });

  final Series series;
  final Map<String, Team> teams;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final sa = series.scoreA ?? 0;
    final sb = series.scoreB ?? 0;
    final done = series.isFinished;
    final aWon = done && sa > sb;
    final bWon = done && sb > sa;
    final dim = TextStyle(color: muted);

    final info = [
      if (series.roundLabel != null) series.roundLabel!,
      'Bo${series.bestOf}',
    ].join(' · ');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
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
                  if (series.status == 'live')
                    const _Badge('EN JUEGO', AppColors.live)
                  else if (done)
                    const _Badge('FINAL', AppColors.miss),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _Side(team: teams[series.teamAId], dimmed: bWon),
                  ),
                  SizedBox(
                    width: 110,
                    child: Column(
                      children: [
                        if (done)
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: '$sa', style: aWon ? null : dim),
                                const TextSpan(text: '  –  '),
                                TextSpan(text: '$sb', style: bWon ? null : dim),
                              ],
                            ),
                            style: theme.textTheme.headlineMedium,
                          )
                        else
                          Text(
                            'VS',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: muted,
                            ),
                          ),
                        Text(
                          formatDateTimeEs(series.scheduledAt),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _Side(team: teams[series.teamBId], dimmed: aWon),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.team, required this.dimmed});

  final Team? team;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final color = team?.color ?? Colors.transparent;
    return Opacity(
      opacity: dimmed ? 0.4 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 52, height: 52, child: AssetPic(team?.logoAsset)),
            const SizedBox(height: 4),
            Text(
              team?.shortName ?? 'Por definir',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }
}
