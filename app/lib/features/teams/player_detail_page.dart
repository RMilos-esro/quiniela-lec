import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import 'player_stats_data.dart';
import 'teams_data.dart';

class PlayerDetailPage extends ConsumerStatefulWidget {
  const PlayerDetailPage({
    super.key,
    required this.teamId,
    required this.playerId,
  });

  final String teamId;
  final String playerId;

  @override
  ConsumerState<PlayerDetailPage> createState() => _PlayerDetailPageState();
}

class _PlayerDetailPageState extends ConsumerState<PlayerDetailPage> {
  String? _selectedCompetition;

  @override
  Widget build(BuildContext context) {
    final rosters = ref.watch(rostersProvider);
    final stats = ref.watch(playerStatsProvider);

    return rosters.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => Scaffold(
        appBar: AppBar(),
        body: ErrorRetry(
          message: 'No se pudo cargar el jugador.',
          onRetry: () => ref.invalidate(rostersProvider),
        ),
      ),
      data: (entries) {
        RosterEntry? player;
        for (final entry in entries) {
          if (entry.team.id == widget.teamId &&
              entry.playerId == widget.playerId) {
            player = entry;
            break;
          }
        }
        if (player == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Jugador no encontrado.')),
          );
        }

        return Scaffold(
          appBar: AppBar(title: Text(player.nickname)),
          body: stats.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => ErrorRetry(
              message: 'No se pudieron cargar las estadísticas de 2026.',
              onRetry: () => ref.invalidate(playerStatsProvider),
            ),
            data: (statsByPlayer) => _buildDetails(
              context,
              player!,
              statsByPlayer[widget.playerId] ?? const <PlayerSeasonStats>[],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetails(
    BuildContext context,
    RosterEntry player,
    List<PlayerSeasonStats> seasons,
  ) {
    final theme = Theme.of(context);
    final selected = seasons.isEmpty
        ? null
        : seasons.firstWhere(
            (season) => season.competition == _selectedCompetition,
            orElse: () => seasons.first,
          );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SizedBox(
          height: 240,
          child: AssetPic(
            player.imageAsset,
            fit: BoxFit.contain,
            alignment: Alignment.center,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '${player.team.name} · ${player.role}',
          style: theme.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        if (seasons.isEmpty)
          const Text(
            'No hay estadísticas de 2026 para este jugador.',
            textAlign: TextAlign.center,
          )
        else ...[
          Text('Estadísticas 2026', style: theme.textTheme.titleLarge),
          if (seasons.length > 1)
            DropdownButton<String>(
              value: selected!.competition,
              isExpanded: true,
              items: [
                for (final season in seasons)
                  DropdownMenuItem(
                    value: season.competition,
                    child: Text(season.competition),
                  ),
              ],
              onChanged: (competition) =>
                  setState(() => _selectedCompetition = competition),
            ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              _StatTile(label: 'Partidas', value: '${selected!.games}'),
              _StatTile(
                label: 'Victorias',
                value:
                    '${selected.wins} (${selected.winRatePercent.toStringAsFixed(1)}%)',
              ),
              _StatTile(
                label: 'KDA',
                value: selected.kda?.toStringAsFixed(2) ?? '—',
              ),
              _StatTile(
                label: 'Daño/min',
                value: selected.dpm?.toStringAsFixed(1) ?? '—',
              ),
              _StatTile(
                label: 'Visión/min',
                value: selected.vspm?.toStringAsFixed(2) ?? '—',
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Campeones', style: theme.textTheme.titleLarge),
          if (selected.champions.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('No hay datos de campeones para esta competición.'),
            )
          else
            for (final champion in selected.champions)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(champion.champion),
                subtitle: Text(
                  '${champion.wins} victorias en ${champion.games} partidas',
                ),
                trailing: Text(
                  '${champion.winRatePercent.toStringAsFixed(1)}%',
                  style: theme.textTheme.titleSmall,
                ),
              ),
        ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(
              value,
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
