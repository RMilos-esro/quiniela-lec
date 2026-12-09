import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/ticker.dart';
import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import '../leagues/leagues_data.dart';
import '../predictions/predictions_data.dart';
import '../teams/teams_data.dart';
import 'schedule_data.dart';
import '../../core/config/app_config.dart';
import '../../core/widgets/hud.dart';

/// Pestana Inicio: proximo partido, mi estado, proximas series, ultimos
/// resultados y clasificacion.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(tickProvider);
    final locks = ref.watch(seriesLocksProvider);
    final seriesAsync = ref.watch(seriesProvider);
    final standings = ref.watch(standingsProvider);
    final teams = ref.watch(teamsByIdProvider);
    final preds = ref
        .watch(myPredictionsProvider)
        .when(
          data: (p) => p,
          loading: () => const <String, Prediction>{},
          error: (error, stack) => const <String, Prediction>{},
        );
    final points = ref
        .watch(myPointsProvider)
        .when(
          data: (p) => p.bySeries,
          loading: () => const <String, int>{},
          error: (error, stack) => const <String, int>{},
        );

    return Scaffold(
      appBar: AppBar(actions: const [ProfileAction()]),
      body: seriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: 'No se pudo cargar el calendario.',
          onRetry: () => ref.invalidate(seriesProvider),
        ),
        data: (all) {
          final pending = all.where((s) => !s.isFinished).toList();
          final hero = pending
              .where((s) => s.teamAId != null && s.teamBId != null)
              .firstOrNull;
          final next = pending.where((s) => s.id != hero?.id).take(7).toList();
          final results = all
              .where((s) => s.isFinished)
              .toList()
              .reversed
              .take(5)
              .toList();

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(seriesProvider);
              ref.invalidate(standingsProvider);
              ref.invalidate(myPredictionsProvider);
              ref.invalidate(myPointsProvider);
              ref.invalidate(globalLeaderboardProvider);
              await ref.read(seriesProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                const ScreenHeadline(
                  kicker: 'LEC · $kSeasonLabel',
                  title: 'Inicio',
                ),
                if (all.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'El calendario aún no está cargado. Aparecerá aquí en '
                        'cuanto Riot lo publique.',
                      ),
                    ),
                  )
                else ...[
                  if (hero != null)
                    FadeSlideIn(
                      child: HudCorners(
                        child: _NextSeriesHero(
                          series: hero,
                          teams: teams,
                          prediction: preds[hero.id],
                          lockAt: locks[hero.id] ?? hero.scheduledAt,
                        ),
                      ),
                    ),
                  const _PendingPicksBanner(),
                  const SizedBox(height: 8),
                  const FadeSlideIn(
                    delay: Duration(milliseconds: 80),
                    child: _StatusStrip(),
                  ),
                  if (pending.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: Text('No quedan series pendientes.'),
                    ),
                  if (next.isNotEmpty) ...[
                    const _SectionTitle('Próximas series'),
                    SizedBox(
                      height: 132,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: next.length,
                        separatorBuilder: (context, i) =>
                            const SizedBox(width: 8),
                        itemBuilder: (context, i) =>
                            _MiniSeries(series: next[i], teams: teams),
                      ),
                    ),
                  ],
                  if (results.isNotEmpty) ...[
                    const _SectionTitle('Últimos resultados'),
                    for (final s in results)
                      _ResultRow(
                        series: s,
                        teams: teams,
                        prediction: preds[s.id],
                        points: points[s.id] ?? 0,
                      ),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => context.go('/calendario'),
                      icon: const Icon(Icons.calendar_month),
                      label: const Text('Ver calendario completo'),
                    ),
                  ),
                ],
                const _SectionTitle('Clasificación'),
                standings.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (error, stack) =>
                      const Text('No se pudo cargar la clasificación.'),
                  data: (rows) =>
                      _StandingsCard(rows: rows, series: all, teams: teams),
                ),
                const _StandingsNote(),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => HudTitle(text);
}

/// Aviso de las series pendientes que cierran en la siguiente jornada.
class _PendingPicksBanner extends ConsumerWidget {
  const _PendingPicksBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(tickProvider);
    final series = ref.watch(seriesProvider).value ?? const <Series>[];
    final preds = ref.watch(myPredictionsProvider).value;
    final locks = ref.watch(seriesLocksProvider);
    if (preds == null) return const SizedBox.shrink();

    final now = DateTime.now();
    DateTime lockOf(Series s) => locks[s.id] ?? s.scheduledAt;
    final open = [
      for (final s in series)
        if (!s.isFinished &&
            s.teamAId != null &&
            s.teamBId != null &&
            now.isBefore(lockOf(s)) &&
            !preds.containsKey(s.id))
          s,
    ];
    if (open.isEmpty) return const SizedBox.shrink();

    final next = open.map(lockOf).reduce((a, b) => a.isBefore(b) ? a : b);
    final n = open.where((s) => lockOf(s) == next).length;
    final theme = Theme.of(context);
    final color = next.difference(now) < const Duration(hours: 24)
        ? AppColors.warn
        : theme.colorScheme.primary;

    return Card(
      child: InkWell(
        onTap: () => context.go('/quiniela'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.schedule, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${n == 1 ? 'Te falta 1 partido' : 'Te faltan $n partidos'} '
                  'por pronosticar · cierra ${formatRemaining(next.difference(now))}',
                  style: theme.textTheme.titleMedium?.copyWith(color: color),
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Hero

class _NextSeriesHero extends StatelessWidget {
  const _NextSeriesHero({
    required this.series,
    required this.teams,
    required this.prediction,
    required this.lockAt,
  });

  final Series series;
  final Map<String, Team> teams;
  final Prediction? prediction;
  final DateTime lockAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final a = teams[series.teamAId];
    final b = teams[series.teamBId];
    final aColor = a?.color ?? Colors.transparent;
    final bColor = b?.color ?? Colors.transparent;
    final live = series.status == 'live';
    final locked = live || !DateTime.now().isBefore(lockAt);
    final p = prediction;
    final info = [
      if (series.roundLabel != null) series.roundLabel!,
      'Bo${series.bestOf}',
    ].join(' · ');

    final Widget action;
    if (p != null) {
      final pick =
          '${teams[p.winnerId]?.shortName ?? '?'} '
          '${series.winsNeeded}-${p.loserWins}';
      action = Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          const Icon(Icons.check_circle, size: 18, color: AppColors.hit),
          Text('Tu pronóstico: $pick', style: theme.textTheme.titleMedium),
          if (!locked)
            TextButton(
              onPressed: () => context.go('/quiniela'),
              child: const Text('Cambiar'),
            ),
        ],
      );
    } else if (locked) {
      action = Text(
        'Sin pronóstico',
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium?.copyWith(color: AppColors.miss),
      );
    } else {
      action = FilledButton.icon(
        onPressed: () => context.go('/quiniela'),
        icon: const Icon(Icons.edit_note),
        label: const Text('PRONOSTICAR'),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              aColor.withValues(alpha: 0.32),
              aColor.withValues(alpha: 0),
              bColor.withValues(alpha: 0),
              bColor.withValues(alpha: 0.32),
            ],
            stops: const [0, 0.4, 0.6, 1],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                'PRÓXIMA SERIE · ${info.toUpperCase()}',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: muted,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _HeroTeam(team: a)),
                  SizedBox(
                    width: 120,
                    child: Column(
                      children: [
                        if (live)
                          Text(
                            'EN JUEGO',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: AppColors.live,
                            ),
                          )
                        else
                          _Countdown(series.scheduledAt),
                        const SizedBox(height: 4),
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
                  Expanded(child: _HeroTeam(team: b)),
                ],
              ),
              const SizedBox(height: 16),
              action,
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroTeam extends StatelessWidget {
  const _HeroTeam({required this.team});

  final Team? team;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(width: 64, height: 64, child: AssetPic(team?.logoAsset)),
        const SizedBox(height: 6),
        Text(
          team?.shortName ?? 'Por definir',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ],
    );
  }
}

/// Cuenta atras en vivo; se pone ambar cuando queda menos de 3 horas.
class _Countdown extends StatefulWidget {
  const _Countdown(this.target);

  final DateTime target;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = widget.target.difference(DateTime.now());
    if (d.isNegative) {
      return Text('EMPEZANDO', style: theme.textTheme.titleLarge);
    }
    final hms =
        '${_two(d.inHours % 24)}:${_two(d.inMinutes % 60)}:'
        '${_two(d.inSeconds % 60)}';
    return Text(
      d.inDays > 0 ? '${d.inDays}d $hms' : hms,
      style: theme.textTheme.headlineSmall?.copyWith(
        color: d < const Duration(hours: 3)
            ? AppColors.warn
            : theme.colorScheme.onSurface,
      ),
    );
  }
}

// ------------------------------------------------------------- Mi estado

class _StatusStrip extends ConsumerWidget {
  const _StatusStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final me = supabase.auth.currentUser?.id;
    final total = ref
        .watch(myPointsProvider)
        .when<int?>(
          data: (p) => p.total,
          loading: () => null,
          error: (error, stack) => null,
        );
    final rank = ref
        .watch(globalLeaderboardProvider)
        .when<int?>(
          data: (rows) {
            for (final r in rows) {
              if (r.userId == me) return r.rank;
            }
            return null;
          },
          loading: () => null,
          error: (error, stack) => null,
        );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/ranking'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _Stat('POSICIÓN', rank == null ? '—' : '#$rank'),
              Container(
                width: 1,
                height: 32,
                margin: const EdgeInsets.symmetric(horizontal: 20),
                color: theme.colorScheme.outlineVariant,
              ),
              _Stat(
                'PUNTOS',
                total?.toString() ?? '…',
                color: theme.colorScheme.primary,
              ),
              const Spacer(),
              Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 1,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

// ------------------------------------------------------ Proximas series

class _MiniSeries extends StatelessWidget {
  const _MiniSeries({required this.series, required this.teams});

  final Series series;
  final Map<String, Team> teams;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final a = teams[series.teamAId];
    final b = teams[series.teamBId];

    return SizedBox(
      width: 156,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go('/quiniela'),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  (series.roundLabel ?? 'Bo${series.bestOf}').toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: muted,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: AssetPic(a?.logoAsset),
                    ),
                    Text('VS', style: theme.textTheme.titleSmall),
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: AssetPic(b?.logoAsset),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${a?.shortName ?? '?'} vs ${b?.shortName ?? '?'}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  formatDateTimeEs(series.scheduledAt),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ Resultados

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.series,
    required this.teams,
    required this.prediction,
    required this.points,
  });

  final Series series;
  final Map<String, Team> teams;
  final Prediction? prediction;
  final int points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sa = series.scoreA ?? 0;
    final sb = series.scoreB ?? 0;
    final aWon = sa > sb;
    final winnerId = aWon ? series.teamAId : series.teamBId;
    final p = prediction;
    final hit = p != null && p.winnerId == winnerId;
    final exact = p != null && hit && p.loserWins == (sa < sb ? sa : sb);

    final Widget mark;
    if (p == null) {
      mark = const Icon(Icons.remove, color: AppColors.miss);
    } else if (hit) {
      mark = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (points > 0)
            Text(
              '+$points',
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.hit,
              ),
            ),
          const SizedBox(width: 4),
          Icon(
            exact ? Icons.stars : Icons.check_circle,
            size: 20,
            color: AppColors.hit,
          ),
        ],
      );
    } else {
      mark = const Icon(Icons.cancel_outlined, color: AppColors.miss);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: _ResultSide(
                  team: teams[series.teamAId],
                  dimmed: !aWon,
                  logoFirst: true,
                ),
              ),
            ),
            Text('$sa – $sb', style: theme.textTheme.headlineSmall),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: _ResultSide(
                  team: teams[series.teamBId],
                  dimmed: aWon,
                  logoFirst: false,
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 64,
              child: Align(alignment: Alignment.centerRight, child: mark),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultSide extends StatelessWidget {
  const _ResultSide({
    required this.team,
    required this.dimmed,
    required this.logoFirst,
  });

  final Team? team;
  final bool dimmed;
  final bool logoFirst;

  @override
  Widget build(BuildContext context) {
    final logo = SizedBox(
      width: 32,
      height: 32,
      child: AssetPic(team?.logoAsset),
    );
    final name = Flexible(
      child: Text(
        team?.shortName ?? '?',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
    return Opacity(
      opacity: dimmed ? 0.4 : 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: logoFirst
            ? [logo, const SizedBox(width: 8), name]
            : [name, const SizedBox(width: 8), logo],
      ),
    );
  }
}

// ---------------------------------------------------------- Clasificacion

class _StandingsCard extends StatelessWidget {
  const _StandingsCard({
    required this.rows,
    required this.series,
    required this.teams,
  });

  final List<StandingRow> rows;
  final List<Series> series;
  final Map<String, Team> teams;

  /// Próximo rival: la primera serie pendiente con los dos equipos definidos.
  String? _nextOf(String teamId) {
    for (final s in series) {
      if (s.isFinished || s.teamAId == null || s.teamBId == null) continue;
      final opp = s.teamAId == teamId
          ? s.teamBId
          : s.teamBId == teamId
          ? s.teamAId
          : null;
      if (opp != null) return 'Próx: vs ${teams[opp]?.shortName ?? '?'}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, c) {
          // La racha solo cabe en pantallas anchas.
          final showForm = c.maxWidth >= 480;
          return Column(
            children: [
              _StandingsHeader(showForm: showForm),
              const Divider(height: 1),
              for (var i = 0; i < rows.length; i++) ...[
                _StandingTile(
                  row: rows[i],
                  index: i,
                  next: _nextOf(rows[i].team.id),
                  showForm: showForm,
                ),
                if (i == 5 && rows.length > 6)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.10),
                      border: Border.symmetric(
                        horizontal: BorderSide(
                          color: scheme.primary.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.arrow_upward,
                          size: 12,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'CLASIFICADOS A PLAYOFFS',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.primary,
                                letterSpacing: 1,
                              ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _StandingsHeader extends StatelessWidget {
  const _StandingsHeader({required this.showForm});

  final bool showForm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      letterSpacing: 1,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text('#', textAlign: TextAlign.center, style: style),
          ),
          const SizedBox(width: 58), // hueco del logo
          Expanded(child: Text('EQUIPO', style: style)),
          if (showForm) SizedBox(width: 74, child: Text('RACHA', style: style)),
          SizedBox(
            width: 56,
            child: Text('V-D', textAlign: TextAlign.right, style: style),
          ),
          SizedBox(
            width: 40,
            child: Text('DIF', textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}

class _StandingTile extends StatelessWidget {
  const _StandingTile({
    required this.row,
    required this.index,
    required this.next,
    required this.showForm,
  });

  final StandingRow row;
  final int index;
  final String? next;
  final bool showForm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final diff = row.gameDiff;
    return Ink(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            row.team.color.withValues(alpha: 0.30),
            row.team.color.withValues(alpha: 0),
          ],
          stops: const [0, 0.65],
        ),
        border: Border(
          left: BorderSide(
            color: index < 6 ? scheme.primary : Colors.transparent,
            width: 4,
          ),
        ),
      ),
      child: InkWell(
        onTap: () => context.go('/equipos/${row.team.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '${index + 1}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 36,
                height: 36,
                child: AssetPic(row.team.logoAsset),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.team.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    if (next != null)
                      Text(
                        next!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (showForm) SizedBox(width: 74, child: _FormDots(row.form)),
              SizedBox(
                width: 56,
                child: Text(
                  '${row.seriesW}-${row.seriesL}${row.tiedUnresolved ? '*' : ''}',
                  textAlign: TextAlign.right,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  '${diff >= 0 ? '+' : ''}$diff',
                  textAlign: TextAlign.right,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Últimas 5 series: verde = victoria, gris = derrota, hueco = sin jugar.
class _FormDots extends StatelessWidget {
  const _FormDots(this.form);

  final List<bool> form;

  @override
  Widget build(BuildContext context) {
    final empty = Theme.of(context).colorScheme.outlineVariant;
    return Row(
      children: [
        for (var i = 0; i < 5; i++)
          Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < 5 - form.length
                  ? empty
                  : form[i - (5 - form.length)]
                  ? AppColors.hit
                  : AppColors.miss,
            ),
          ),
      ],
    );
  }
}

class _StandingsNote extends StatelessWidget {
  const _StandingsNote();

  static const _detail =
      'Los 6 primeros llegan a playoffs. Desempate aproximado: duelo directo, '
      'partidas y fuerza de victoria. Un * indica un empate que estos datos '
      'no pueden resolver; lo decide Riot (por ejemplo, con el tiempo de '
      'victoria o un partido de desempate).';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            'Top 6 a playoffs · * empate sin resolver',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Cómo se desempata',
          icon: const Icon(Icons.info_outline, size: 20),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Desempate'),
              content: const Text(_detail),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
