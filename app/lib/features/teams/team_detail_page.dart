import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import 'teams_data.dart';
import '../../core/widgets/team_backdrop.dart';
import '../../core/utils/date_format.dart';
import '../../core/widgets/hud.dart';
import '../schedule/schedule_data.dart';

const _playersGrid = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 220,
  mainAxisSpacing: 12,
  crossAxisSpacing: 12,
  childAspectRatio: 0.8,
);

class TeamDetailPage extends ConsumerWidget {
  const TeamDetailPage({super.key, required this.teamId});

  final String teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosters = ref.watch(rostersProvider);

    return rosters.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => Scaffold(
        appBar: AppBar(),
        body: ErrorRetry(
          message: 'No se pudo cargar la plantilla.',
          onRetry: () => retryFromSplit(ref),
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
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            actions: const [ProfileAction()],
          ),
          body: TeamBackdrop(
            team: team,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: kToolbarHeight + MediaQuery.paddingOf(context).top,
                  ),
                ),
                SliverToBoxAdapter(
                  child: FadeSlideIn(child: _TeamHeader(team: team)),
                ),
                ..._playerSection(context, 'Titulares', starters),
                if (subs.isNotEmpty)
                  ..._playerSection(context, 'Suplentes', subs),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        );
      },
    );
  }
}

List<Widget> _playerSection(
  BuildContext context,
  String title,
  List<RosterEntry> players,
) {
  return [
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: HudTitle(title),
      ),
    ),
    SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid.builder(
        gridDelegate: _playersGrid,
        itemCount: players.length,
        itemBuilder: (context, i) => FadeSlideIn(
          delay: Duration(milliseconds: 50 * i),
          child: _PlayerCard(entry: players[i]),
        ),
      ),
    ),
  ];
}

class _TeamHeader extends ConsumerWidget {
  const _TeamHeader({required this.team});

  final Team team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final teams = ref.watch(teamsByIdProvider);

    final rows = ref.watch(standingsProvider).value ?? const <StandingRow>[];
    final i = rows.indexWhere((r) => r.team.id == team.id);
    final row = i < 0 ? null : rows[i];
    // Sin series jugadas la posición es solo orden alfabético: no se muestra.
    final played = row != null && row.seriesW + row.seriesL > 0;

    final series = ref.watch(seriesProvider).value ?? const <Series>[];
    final next = series
        .where(
          (s) =>
              !s.isFinished &&
              s.teamAId != null &&
              s.teamBId != null &&
              (s.teamAId == team.id || s.teamBId == team.id),
        )
        .firstOrNull;
    final opp = next == null
        ? null
        : teams[next.teamAId == team.id ? next.teamBId : next.teamAId];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(width: 96, height: 96, child: AssetPic(team.logoAsset)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (played)
                      Text(
                        '/ #${i + 1} · ${row.seriesW}-${row.seriesL}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          letterSpacing: 2,
                        ),
                      ),
                    Text(
                      team.name.toUpperCase(),
                      style: theme.textTheme.displaySmall?.copyWith(
                        height: 1.05,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (next != null && opp != null) ...[
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: InkWell(
                onTap: () => context.go('/quiniela'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Text(
                        'PRÓXIMO',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: muted,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: AssetPic(opp.logoAsset),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'vs ${opp.shortName} · '
                          '${formatDateTimeEs(next.scheduledAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({required this.entry});

  final RosterEntry entry;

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
                  Row(
                    children: [
                      _RoleIcon(entry.role, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        entry.role,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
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
