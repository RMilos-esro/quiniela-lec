import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import 'player_stats_data.dart';
import 'teams_data.dart';

const _playersGrid = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 220,
  mainAxisSpacing: 12,
  crossAxisSpacing: 12,
  childAspectRatio: 0.6,
);

class TeamDetailPage extends ConsumerWidget {
  const TeamDetailPage({super.key, required this.teamId});

  final String teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          message: 'No se pudo cargar la plantilla.',
          onRetry: () => ref.invalidate(rostersProvider),
        ),
      ),
      data: (all) {
        final entries = rosterOf(all, teamId);
        if (entries.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Equipo no encontrado.')),
          );
        }

        final team = entries.first.team;
        final starters = entries.where((e) => e.isStarter).toList();
        final subs = entries.where((e) => !e.isStarter).toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(team.name),
            actions: const [ProfileAction()],
          ),
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _TeamHeader(team: team)),
              if (stats.hasError)
                SliverToBoxAdapter(
                  child: ErrorRetry(
                    message:
                        'No se pudieron cargar las estadísticas de 2026. '
                        'Comprueba que ejecutaste sql/10.stats.sql y '
                        'sql/11_stats_data.sql en Supabase.',
                    onRetry: () => ref.invalidate(playerStatsProvider),
                  ),
                ),
              ..._playerSection(
                context,
                'Titulares',
                starters,
                stats:
                    stats.asData?.value ??
                    const <String, List<PlayerSeasonStats>>{},
                statsLoading: stats.isLoading,
              ),
              if (subs.isNotEmpty)
                ..._playerSection(
                  context,
                  'Suplentes',
                  subs,
                  stats:
                      stats.asData?.value ??
                      const <String, List<PlayerSeasonStats>>{},
                  statsLoading: stats.isLoading,
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        );
      },
    );
  }
}

List<Widget> _playerSection(
  BuildContext context,
  String title,
  List<RosterEntry> players, {
  required Map<String, List<PlayerSeasonStats>> stats,
  required bool statsLoading,
}) {
  return [
    SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      sliver: SliverToBoxAdapter(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
    ),
    SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid.builder(
        gridDelegate: _playersGrid,
        itemCount: players.length,
        itemBuilder: (context, i) => _PlayerCard(
          entry: players[i],
          stats: stats[players[i].playerId] ?? const <PlayerSeasonStats>[],
          statsLoading: statsLoading,
        ),
      ),
    ),
  ];
}

class _TeamHeader extends StatelessWidget {
  const _TeamHeader({required this.team});

  final Team team;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          SizedBox(width: 72, height: 72, child: AssetPic(team.logoAsset)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(team.name, style: theme.textTheme.headlineSmall),
                Text(
                  team.shortName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.entry,
    required this.stats,
    required this.statsLoading,
  });

  final RosterEntry entry;
  final List<PlayerSeasonStats> stats;
  final bool statsLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(
          '/equipos/${entry.team.id}/jugadores/${entry.playerId}',
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: AssetPic(
                entry.imageAsset,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.nickname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.role,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _PlayerStatsSummary(
                    stats: stats,
                    loading: statsLoading,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerStatsSummary extends StatefulWidget {
  const _PlayerStatsSummary({
    required this.stats,
    required this.loading,
    required this.style,
  });

  final List<PlayerSeasonStats> stats;
  final bool loading;
  final TextStyle? style;

  @override
  State<_PlayerStatsSummary> createState() => _PlayerStatsSummaryState();
}

class _PlayerStatsSummaryState extends State<_PlayerStatsSummary> {
  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return const Center(
        child: SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (widget.stats.isEmpty) {
      return Text('Sin datos de 2026', style: widget.style);
    }

    final player = widget.stats.firstWhere(
      (stat) => stat.competition == _selectedCompetition,
      orElse: () => widget.stats.first,
    );
    final topChampions = player.champions.take(2);
    String value(double? number, {int decimals = 1}) =>
        number?.toStringAsFixed(decimals) ?? '—';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.stats.length > 1)
          DropdownButton<String>(
            value: player.competition,
            isExpanded: true,
            style: widget.style,
            items: [
              for (final stat in widget.stats)
                DropdownMenuItem(
                  value: stat.competition,
                  child: Text(
                    stat.competition,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (competition) =>
                setState(() => _selectedCompetition = competition),
          ),
        Text(
          '${player.competition} 2026 · ${player.games} partidas',
          style: widget.style,
        ),
        const SizedBox(height: 2),
        Text(
          'KDA ${value(player.kda, decimals: 2)} · '
          'Daño/min ${value(player.dpm)}',
          style: widget.style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          'Visión ${value(player.vspm, decimals: 2)} · '
          '${player.winRatePercent.toStringAsFixed(0)}% victorias',
          style: widget.style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        for (final champion in topChampions)
          Text(
            '${champion.champion}: '
            '${champion.winRatePercent.toStringAsFixed(0)}% '
            '(${champion.wins}/${champion.games})',
            style: widget.style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        if (player.champions.isNotEmpty)
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => _showChampions(context, player),
            child: Text('Ver campeones (${player.champions.length})'),
          ),
      ],
    );
  }

  String? _selectedCompetition;

  void _showChampions(BuildContext context, PlayerSeasonStats player) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.8,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Campeones · ${player.competition} 2026',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: player.champions.length,
                  itemBuilder: (context, index) {
                    final champion = player.champions[index];
                    return ListTile(
                      title: Text(champion.champion),
                      subtitle: Text(
                        '${champion.wins} victorias en ${champion.games} partidas',
                      ),
                      trailing: Text(
                        '${champion.winRatePercent.toStringAsFixed(1)}%',
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
