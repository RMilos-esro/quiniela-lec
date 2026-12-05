import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_format.dart';
import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import '../teams/teams_data.dart';
import 'preseason_data.dart';

const _playoffSlots = 6;
const _gold = Color(0xFFFFC53D);

class PreseasonPage extends ConsumerStatefulWidget {
  const PreseasonPage({super.key});

  @override
  ConsumerState<PreseasonPage> createState() => _PreseasonPageState();
}

class _PreseasonPageState extends ConsumerState<PreseasonPage> {
  final Set<String> _playoffs = {};
  String? _champion;
  bool _loaded = false;
  bool _saving = false;

  /// Copia las elecciones guardadas al estado local, solo la primera vez.
  void _loadFrom(PreseasonPicks? picks) {
    if (_loaded) return;
    _loaded = true;
    if (picks != null) {
      _playoffs.addAll(picks.playoffIds);
      _champion = picks.championId;
    }
  }

  void _toggle(Team team) {
    if (!_playoffs.contains(team.id) && _playoffs.length >= _playoffSlots) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Solo puedes elegir 6 equipos.')),
      );
      return;
    }
    setState(() {
      if (_playoffs.contains(team.id)) {
        _playoffs.remove(team.id);
        if (_champion == team.id) _champion = null;
      } else {
        _playoffs.add(team.id);
      }
    });
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_playoffs.length != _playoffSlots ||
        _champion == null ||
        !_playoffs.contains(_champion)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Elige 6 equipos y marca el campeón para guardar.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final client = ref.read(supabaseClientProvider);
      final split = await ref.read(currentSplitProvider.future);
      await client.from('preseason_picks').upsert({
        'user_id': client.auth.currentUser!.id,
        'split_id': split.id,
        'champion_team_id': _champion,
        'playoff_team_ids': _playoffs.toList(),
      }, onConflict: 'user_id,split_id');
      ref.invalidate(preseasonProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Elecciones guardadas.')),
      );
    } on PostgrestException catch (e) {
      final closed = e.message.contains('cerrada');
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            closed
                ? 'La pretemporada ya está cerrada.'
                : 'No se pudo guardar: ${e.message}',
          ),
        ),
      );
    } on Exception catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo guardar: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final split = ref.watch(currentSplitProvider);
    final teams = ref.watch(teamsProvider);
    final picks = ref.watch(preseasonProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pretemporada'),
        actions: const [ProfileAction()],
      ),
      body: _body(context, split, teams, picks),
    );
  }

  Widget _body(
    BuildContext context,
    AsyncValue<SeasonSplit> split,
    AsyncValue<List<Team>> teams,
    AsyncValue<PreseasonPicks?> picks,
  ) {
    if (split.hasError || teams.hasError || picks.hasError) {
      return ErrorRetry(
        message: 'No se pudo cargar la pretemporada.',
        onRetry: () {
          ref.invalidate(currentSplitProvider);
          ref.invalidate(rostersProvider);
          ref.invalidate(preseasonProvider);
        },
      );
    }
    if (!split.hasValue || !teams.hasValue || !picks.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final s = split.requireValue;
    final list = teams.requireValue;
    _loadFrom(picks.requireValue);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    final locked = !DateTime.now().isBefore(s.startsAt);
    final n = _playoffs.length;
    final full = n == _playoffSlots;
    final championSelected = _champion != null && _playoffs.contains(_champion);
    final canSave = !locked && !_saving && full && championSelected;
    final selectedTeams = list.where((t) => _playoffs.contains(t.id)).toList();
    final champion = championSelected
        ? list.firstWhere((t) => t.id == _champion)
        : null;

    final hint = locked
        ? 'Pretemporada cerrada'
        : !full
        ? 'Elige ${_playoffSlots - n} equipo${_playoffSlots - n == 1 ? '' : 's'} más'
        : !championSelected
        ? 'Marca tu campeón'
        : 'Cierra ${formatRemaining(s.startsAt.difference(DateTime.now()))}';

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: locked ? scheme.errorContainer : null,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(locked ? Icons.lock_outline : Icons.schedule),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          locked
                              ? 'La pretemporada está cerrada. Tus elecciones '
                                    'ya no se pueden cambiar.'
                              : 'Cierra el ${formatDateTimeEs(s.startsAt)}. '
                                    'Puedes editar hasta entonces.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Campeón: +10 puntos · Cada equipo de playoffs acertado: +2',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              _SectionHeader('1 · Equipos de playoffs', '$n/$_playoffSlots'),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 120,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.95,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final t = list[i];
                  final sel = _playoffs.contains(t.id);
                  return _TeamTile(
                    team: t,
                    selected: sel,
                    dimmed: full && !sel,
                    enabled: !locked,
                    onTap: () => _toggle(t),
                  );
                },
              ),
              _SectionHeader('2 · Campeón del split', null),
              _ChampionSlot(
                team: champion,
                emptyText: selectedTeams.isEmpty
                    ? 'Elige primero los equipos de playoffs'
                    : 'Elige a tu campeón entre tus equipos',
              ),
              if (selectedTeams.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in selectedTeams)
                      _ChampionOption(
                        team: t,
                        selected: _champion == t.id,
                        enabled: !locked,
                        onTap: () => setState(() => _champion = t.id),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
        Material(
          color: scheme.surfaceContainerLow,
          child: SafeArea(
            top: false,
            child: Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Text(
                    '$n/$_playoffSlots',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: full ? AppColors.hit : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      hint,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: canSave ? _save : null,
                    icon: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(_saving ? 'Guardando…' : 'Guardar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text, this.trailing);

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 1.5,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
        ],
      ),
    );
  }
}

class _TeamTile extends StatelessWidget {
  const _TeamTile({
    required this.team,
    required this.selected,
    required this.dimmed,
    required this.enabled,
    required this.onTap,
  });

  final Team team;
  final bool selected;
  final bool dimmed;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Opacity(
      opacity: dimmed ? 0.4 : 1,
      child: Material(
        color: selected
            ? team.color.withValues(alpha: 0.22)
            : scheme.surfaceContainer,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(
            color: selected ? team.color : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: AssetPic(team.logoAsset)),
                      const SizedBox(height: 6),
                      Text(
                        team.shortName,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ),
              if (selected)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Icon(Icons.check_circle, size: 18, color: team.color),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChampionSlot extends StatelessWidget {
  const _ChampionSlot({required this.team, required this.emptyText});

  final Team? team;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final t = team;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: t == null ? scheme.surfaceContainer : null,
        gradient: t == null
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  t.color.withValues(alpha: 0.35),
                  t.color.withValues(alpha: 0),
                ],
              ),
        border: Border.all(
          color: t == null ? scheme.outlineVariant : _gold,
          width: t == null ? 1 : 2,
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.emoji_events,
            size: 28,
            color: t == null ? scheme.outline : _gold,
          ),
          const SizedBox(height: 8),
          if (t == null)
            Text(
              emptyText,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          else ...[
            SizedBox(width: 80, height: 80, child: AssetPic(t.logoAsset)),
            const SizedBox(height: 8),
            Text(t.name, style: theme.textTheme.headlineSmall),
          ],
        ],
      ),
    );
  }
}

class _ChampionOption extends StatelessWidget {
  const _ChampionOption({
    required this.team,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final Team team;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? _gold.withValues(alpha: 0.15)
          : scheme.surfaceContainerHigh,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(
          color: selected ? _gold : scheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 32, height: 32, child: AssetPic(team.logoAsset)),
              const SizedBox(width: 8),
              Text(
                team.shortName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
