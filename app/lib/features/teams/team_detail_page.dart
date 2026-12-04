import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import 'teams_data.dart';
import '../../core/widgets/team_backdrop.dart';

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
                SliverToBoxAdapter(child: _TeamHeader(team: team)),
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
        itemBuilder: (context, i) => _PlayerCard(entry: players[i]),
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
