import 'package:flutter/material.dart';

import '../../core/utils/date_format.dart';
import '../../core/widgets/asset_image.dart';
import '../teams/teams_data.dart';
import 'schedule_data.dart';

/// Tarjeta de una serie: los dos equipos, y la hora o el marcador.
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
    final a = teams[series.teamAId];
    final b = teams[series.teamBId];
    final sa = series.scoreA ?? 0;
    final sb = series.scoreB ?? 0;
    final aWon = series.isFinished && sa > sb;
    final bWon = series.isFinished && sb > sa;

    final info = [
      if (series.roundLabel != null) series.roundLabel!,
      'Bo${series.bestOf}',
      if (series.isPlayoffs) 'Playoffs',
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
                  Expanded(child: _Side(team: a, won: aWon)),
                  SizedBox(
                    width: 120,
                    child: Column(
                      children: [
                        if (series.isFinished)
                          Text(
                            '${series.scoreA} - ${series.scoreB}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        Text(
                          formatDateTimeEs(series.scheduledAt),
                          textAlign: TextAlign.center,
                          style: series.isFinished
                              ? theme.textTheme.bodySmall
                              : theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: _Side(team: b, won: bWon)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                info,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.team, required this.won});

  final Team? team;
  final bool won;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 44, height: 44, child: AssetPic(team?.logoAsset)),
        const SizedBox(height: 4),
        Text(
          team?.shortName ?? 'Por definir',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: won ? FontWeight.bold : FontWeight.normal,
              ),
        ),
      ],
    );
  }
}
