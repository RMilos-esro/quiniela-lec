import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/utils/ticker.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/keep_alive.dart';
import '../predictions/prediction_list.dart';
import '../ranking/leaderboard_card.dart';
import '../schedule/schedule_data.dart';
import '../teams/teams_data.dart';
import 'leagues_data.dart';
import '../../core/widgets/asset_image.dart';

class LeagueDetailPage extends ConsumerWidget {
  const LeagueDetailPage({super.key, required this.leagueId});

  final String leagueId;

  League? _find(List<League> list) {
    for (final l in list) {
      if (l.id == leagueId) return l;
    }
    return null;
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    League league,
    String action,
  ) async {
    final isDelete = action == 'delete';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isDelete ? '¿Eliminar la liga?' : '¿Salir de la liga?'),
        content: Text(
          isDelete
              ? 'Se borrará para todos sus miembros. Las predicciones y los '
                    'puntos de cada uno no se pierden.'
              : 'Dejarás de ver su ranking. Tus predicciones y puntos no se '
                    'pierden.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isDelete ? 'Eliminar' : 'Salir'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await supabase.rpc(
        isDelete ? 'delete_league' : 'leave_league',
        params: {'p_league': league.id},
      );
      container.invalidate(myLeaguesProvider);
      if (context.mounted) router.go('/ligas');
    } on PostgrestException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leagues = ref.watch(myLeaguesProvider);

    return leagues.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => Scaffold(
        appBar: AppBar(),
        body: ErrorRetry(
          message: 'No se pudo cargar la liga.',
          onRetry: () => ref.invalidate(myLeaguesProvider),
        ),
      ),
      data: (list) {
        final league = _find(list);
        if (league == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Liga no encontrada.')),
          );
        }
        final isOwner = league.ownerId == supabase.auth.currentUser?.id;

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(league.name),
              actions: [
                PopupMenuButton<String>(
                  onSelected: (v) => _onMenu(context, ref, league, v),
                  itemBuilder: (context) => [
                    if (isOwner)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Eliminar liga'),
                      )
                    else
                      const PopupMenuItem(
                        value: 'leave',
                        child: Text('Salir de la liga'),
                      ),
                  ],
                ),
              ],
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Ranking'),
                  Tab(text: 'Pronosticar'),
                  Tab(text: 'Amigos'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _RankingTab(league: league),
                const KeepAliveTab(
                  child: PredictionList(header: [_PredictHint()]),
                ),
                _PicksTab(leagueId: league.id),
              ],
            ),
          ),
        );
      },
    );
  }
}

// -------------------------------------------------------------------- Ranking

class _RankingTab extends ConsumerWidget {
  const _RankingTab({required this.league});

  final League league;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(leagueLeaderboardProvider(league.id));
    final me = supabase.auth.currentUser?.id;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(leagueLeaderboardProvider(league.id));
        await ref.read(leagueLeaderboardProvider(league.id).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _InviteCard(league: league),
          const SizedBox(height: 8),
          board.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, stack) => ErrorRetry(
              message: 'No se pudo cargar el ranking.',
              onRetry: () => retryFromSplit(ref),
            ),
            data: (rows) => LeaderboardCard(rows: rows, meId: me),
          ),
        ],
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.league});

  final League league;

  Future<void> _copy(BuildContext context, String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // El enlace solo tiene sentido en web, donde conocemos la direccion de la app.
    final link = kIsWeb ? '${Uri.base.origin}/join/${league.inviteCode}' : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Código de invitación', style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Row(
              children: [
                SelectableText(
                  league.inviteCode,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    letterSpacing: 2,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Copiar código',
                  icon: const Icon(Icons.copy),
                  onPressed: () =>
                      _copy(context, league.inviteCode, 'Código copiado.'),
                ),
                if (link != null)
                  IconButton(
                    tooltip: 'Copiar enlace de invitación',
                    icon: const Icon(Icons.link),
                    onPressed: () => _copy(context, link, 'Enlace copiado.'),
                  ),
              ],
            ),
            if (league.description != null) ...[
              const SizedBox(height: 4),
              Text(league.description!),
            ],
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- Pronosticar

class _PredictHint extends StatelessWidget {
  const _PredictHint();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Tu predicción es una sola por serie y cuenta en todas tus ligas '
          'y en el ranking global.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------- Amigos

class _PicksTab extends ConsumerWidget {
  const _PicksTab({required this.leagueId});

  final String leagueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(tickProvider);
    final series = ref.watch(seriesProvider);
    final locks = ref.watch(seriesLocksProvider);
    final picks = ref.watch(leaguePicksProvider(leagueId));
    final board = ref.watch(leagueLeaderboardProvider(leagueId));
    final teams = ref.watch(teamsByIdProvider);

    void refresh() {
      ref.invalidate(seriesProvider);
      ref.invalidate(leaguePicksProvider(leagueId));
      ref.invalidate(leagueLeaderboardProvider(leagueId));
      ref.invalidate(leaguePreseasonProvider(leagueId));
    }

    if (series.hasError || picks.hasError || board.hasError) {
      return ErrorRetry(
        message: 'No se pudieron cargar las predicciones.',
        onRetry: () {
          retryFromSplit(ref);
          refresh();
        },
      );
    }
    if (!series.hasValue || !picks.hasValue || !board.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final members = board.requireValue;
    final byKey = <String, LeaguePick>{
      for (final p in picks.requireValue) '${p.userId}|${p.seriesId}': p,
    };
    final now = DateTime.now();
    DateTime lockOf(Series s) => locks[s.id] ?? s.scheduledAt;
    final revealed = series.requireValue
        .where(
          (s) =>
              s.teamAId != null && s.teamBId != null && !lockOf(s).isAfter(now),
        )
        .toList()
        .reversed
        .toList();

    return RefreshIndicator(
      onRefresh: () async {
        refresh();
        await ref.read(seriesProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _PreseasonSection(leagueId: leagueId, teams: teams),
          const SizedBox(height: 8),
          if (revealed.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Cuando cierre cada jornada verás aquí las predicciones de '
                'tus amigos.',
              ),
            )
          else
            for (final s in revealed)
              _SeriesPicks(
                series: s,
                teams: teams,
                members: members,
                picks: byKey,
                locked: !lockOf(s).isAfter(now),
              ),
        ],
      ),
    );
  }
}

class _PreseasonSection extends ConsumerWidget {
  const _PreseasonSection({required this.leagueId, required this.teams});

  final String leagueId;
  final Map<String, Team> teams;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final split = ref.watch(currentSplitProvider);
    final pre = ref.watch(leaguePreseasonProvider(leagueId));
    ref.watch(tickProvider); // 'closed' se recalcula solo al llegar la hora

    final closed = split.when(
      data: (s) => !DateTime.now().isBefore(s.startsAt),
      loading: () => false,
      error: (error, stack) => false,
    );
    final rows = pre.when(
      data: (r) => r,
      loading: () => const <LeaguePreseasonPick>[],
      error: (error, stack) => const <LeaguePreseasonPick>[],
    );
    String short(String id) => teams[id]?.shortName ?? '?';

    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.emoji_events),
        title: const Text('Pretemporada'),
        subtitle: Text(
          closed
              ? 'Elecciones de la liga'
              : 'Se revelan al cerrar la pretemporada',
        ),
        children: [
          if (closed && pre.hasValue && rows.isEmpty)
            const ListTile(
              dense: true,
              title: Text('Nadie ha guardado su pretemporada.'),
            ),
          if (closed && pre.hasError)
            ListTile(
              dense: true,
              title: const Text('No se pudo cargar la pretemporada.'),
              trailing: TextButton(
                onPressed: () =>
                    ref.invalidate(leaguePreseasonProvider(leagueId)),
                child: const Text('Reintentar'),
              ),
            ),
          for (final r in rows)
            ListTile(
              dense: true,
              title: Text(r.username),
              subtitle: Text(
                'Campeón: ${short(r.championId)} · '
                'Playoffs: ${r.playoffIds.map(short).join(', ')}',
              ),
            ),
        ],
      ),
    );
  }
}

class _SeriesPicks extends StatelessWidget {
  const _SeriesPicks({
    required this.series,
    required this.teams,
    required this.members,
    required this.picks,
    required this.locked,
  });

  final Series series;
  final Map<String, Team> teams;
  final List<LeaderRow> members;
  final Map<String, LeaguePick> picks;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final a = teams[series.teamAId]?.shortName ?? '?';
    final b = teams[series.teamBId]?.shortName ?? '?';
    final finished = series.isFinished;
    final scoreA = series.scoreA ?? 0;
    final scoreB = series.scoreB ?? 0;
    final winnerId = finished
        ? (scoreA > scoreB ? series.teamAId : series.teamBId)
        : null;
    final loserWins = scoreA < scoreB ? scoreA : scoreB;
    final round = series.roundLabel;

    return Card(
      child: ExpansionTile(
        title: Row(
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: AssetPic(teams[series.teamAId]?.logoAsset),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(a, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                finished ? '$scoreA – $scoreB' : 'VS',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Flexible(
              child: Text(b, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 28,
              height: 28,
              child: AssetPic(teams[series.teamBId]?.logoAsset),
            ),
          ],
        ),
        subtitle: Text(
          finished
              ? 'Resultado $scoreA-$scoreB'
              : locked
              ? 'Pronósticos cerrados${round != null ? ' · $round' : ''}'
              : 'En juego${round != null ? ' · $round' : ''}',
        ),
        children: [
          for (final m in members)
            _PickRow(
              member: m,
              pick: picks['${m.userId}|${series.id}'],
              series: series,
              teams: teams,
              winnerId: winnerId,
              loserWins: loserWins,
            ),
        ],
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.member,
    required this.pick,
    required this.series,
    required this.teams,
    required this.winnerId,
    required this.loserWins,
  });

  final LeaderRow member;
  final LeaguePick? pick;
  final Series series;
  final Map<String, Team> teams;
  final String? winnerId;
  final int loserWins;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = pick;
    final text = p == null
        ? 'Sin predicción'
        : '${teams[p.winnerId]?.shortName ?? '?'} '
              '${series.winsNeeded}-${p.loserWins}';
    final bool? hit = (series.isFinished && p != null)
        ? p.winnerId == winnerId
        : null;

    return ListTile(
      dense: true,
      title: Text(member.username),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text),
          if (hit != null) ...[
            const SizedBox(width: 8),
            Icon(
              hit ? Icons.check_circle : Icons.cancel_outlined,
              size: 18,
              color: hit ? scheme.primary : scheme.outline,
            ),
          ],
          if (p != null && hit == true && p.loserWins == loserWins)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(Icons.stars, size: 16),
            ),
        ],
      ),
    );
  }
}
