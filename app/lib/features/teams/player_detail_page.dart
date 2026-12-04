import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import 'player_stats_data.dart';
import 'teams_data.dart';
import '../../core/widgets/team_backdrop.dart';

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
  PlayerChampionSortOption _championSort = PlayerChampionSortOption.games;
  bool _championSortAscending = false;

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
          onRetry: () => retryFromSplit(ref),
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
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: Text(player.nickname),
          ),
          body: TeamBackdrop(
            team: player.team,
            child: stats.when(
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
    final sortedChampions = selected == null
        ? const <PlayerChampionStats>[]
        : sortPlayerChampionStats(
            selected.champions,
            sortBy: _championSort,
            ascending: _championSortAscending,
          );

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        kToolbarHeight + MediaQuery.paddingOf(context).top + 8,
        16,
        24,
      ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              clipBehavior: Clip.antiAlias,
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        width: 88,
                        height: 104,
                        child: AssetPic(
                          player.imageAsset,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            player.nickname,
                            style: theme.textTheme.headlineMedium,
                          ),
                          Text(
                            player.team.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Chip(
                            avatar: _RoleIcon(player.role, size: 18),
                            label: Text(player.role),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (seasons.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No hay estadísticas de 2026 para este jugador.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
            ),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Temporada 2026',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              if (seasons.length > 1)
                DropdownButton<String>(
                  value: selected!.competition,
                  items: [
                    for (final season in seasons)
                      DropdownMenuItem(
                        value: season.competition,
                        child: Text(competitionLabel(season.competition)),
                      ),
                  ],
                  onChanged: (competition) =>
                      setState(() => _selectedCompetition = competition),
                ),
            ],
          ),
          Text(
            competitionLabel(selected!.competition),
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth >= 900
                      ? 5
                      : constraints.maxWidth >= 600
                      ? 3
                      : 2;
                  return GridView(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisExtent: 82,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _MetricCard(
                        icon: Icons.sports_esports,
                        label: 'Partidas',
                        value: '${selected.games}',
                      ),
                      _MetricCard(
                        icon: Icons.emoji_events_outlined,
                        label: 'Victorias',
                        value: '${selected.wins}/${selected.games}',
                        detail:
                            '${selected.winRatePercent.toStringAsFixed(1)}% WR',
                      ),
                      _MetricCard(
                        icon: Icons.query_stats,
                        label: 'KDA',
                        value: selected.kda?.toStringAsFixed(2) ?? '—',
                      ),
                      _MetricCard(
                        icon: Icons.bolt,
                        label: 'Daño/min',
                        value: selected.dpm?.toStringAsFixed(1) ?? '—',
                      ),
                      _MetricCard(
                        icon: Icons.visibility_outlined,
                        label: 'Visión/min',
                        value: selected.vspm?.toStringAsFixed(2) ?? '—',
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text('Campeones', style: theme.textTheme.titleLarge),
              ),
              if (selected.champions.isNotEmpty)
                Text(
                  '${selected.champions.length}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (selected.champions.isNotEmpty) ...[
            Row(
              children: [
                Text('Ordenar por', style: theme.textTheme.labelLarge),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<PlayerChampionSortOption>(
                      value: _championSort,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                          value: PlayerChampionSortOption.winRate,
                          child: Text('% de victorias'),
                        ),
                        DropdownMenuItem(
                          value: PlayerChampionSortOption.games,
                          child: Text('Veces elegido'),
                        ),
                      ],
                      onChanged: (sortBy) {
                        if (sortBy != null) {
                          setState(() => _championSort = sortBy);
                        }
                      },
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _championSortAscending
                      ? 'Orden ascendente'
                      : 'Orden descendente',
                  onPressed: () => setState(
                    () => _championSortAscending = !_championSortAscending,
                  ),
                  icon: Icon(
                    _championSortAscending
                        ? Icons.arrow_upward
                        : Icons.arrow_downward,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
          if (selected.champions.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No hay datos de campeones para esta competición.'),
              ),
            )
          else
            for (final champion in sortedChampions)
              _ChampionStatCard(champion: champion),
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                icon,
                color: theme.colorScheme.onPrimaryContainer,
                size: 17,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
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

class _ChampionStatCard extends StatelessWidget {
  const _ChampionStatCard({required this.champion});

  final PlayerChampionStats champion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final winRate = champion.games == 0 ? 0.0 : champion.wins / champion.games;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            _ChampionIcon(champion: champion.champion),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    champion.champion,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${champion.wins} V · ${champion.games - champion.wins} D'
                    ' · ${champion.games} partidas'
                    '${champion.kda == null ? '' : ' · KDA ${champion.kda!.toStringAsFixed(2)}'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: winRate,
                      minHeight: 5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 52,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${champion.winRatePercent.toStringAsFixed(0)}%',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('victorias', style: theme.textTheme.labelSmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChampionIcon extends StatelessWidget {
  const _ChampionIcon({required this.champion});

  final String champion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconName = switch (champion
        .trim()
        .toLowerCase()
        .replaceAll('.', '')
        .replaceAll(RegExp(r'\s+'), '_')) {
      'leblanc' => 'le_blanc',
      'zaahen' => 'zaheen',
      final name => name,
    };

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.asset(
        'assets/icon_champions/$iconName.png',
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          width: 56,
          height: 56,
          color: theme.colorScheme.surfaceContainerHighest,
          child: Icon(
            Icons.shield_outlined,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _RoleIcon extends StatelessWidget {
  const _RoleIcon(this.role, {this.size = 18});

  final String role;
  final double size;

  static const _files = {
    'TOP': 'Top_icon.png',
    'JUNGLE': 'Jungle_icon.png',
    'MID': 'Mid_icon.png',
    'ADC': 'ADC_icon.png',
    'SUPPORT': 'Support_icon.png',
  };

  @override
  Widget build(BuildContext context) {
    final file = _files[role.toUpperCase()];
    if (file == null) return Icon(Icons.sports_esports, size: size);
    return Image.asset(
      'assets/role_icons/$file',
      width: size,
      height: size,
      errorBuilder: (context, error, stack) =>
          Icon(Icons.sports_esports, size: size),
    );
  }
}
