import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/supabase/db_errors.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/ticker.dart';
import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import '../teams/teams_data.dart';
import 'preseason_data.dart';

const _playoffSlots = kPlayoffSlots;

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

  @override
  void initState() {
    super.initState();
    // Copia las elecciones guardadas al estado local una sola vez, sin
    // modificar estado dentro de build().
    final current = ref.read(preseasonProvider);
    if (current.hasValue) _loadFrom(current.requireValue);
    ref.listenManual(preseasonProvider, (_, next) {
      if (!_loaded && next.hasValue) {
        setState(() => _loadFrom(next.requireValue));
      }
    });
  }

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

    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _saving = true);
    try {
      final client = ref.read(supabaseClientProvider);
      final split = await ref.read(currentSplitProvider.future);
      await client.from('preseason_picks').upsert({
        'user_id': client.auth.currentUser?.id,
        'split_id': split.id,
        'champion_team_id': _champion,
        'playoff_team_ids': _playoffs.toList(),
      }, onConflict: 'user_id,split_id');
      container.invalidate(preseasonProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Elecciones guardadas.')),
      );
    } on PostgrestException catch (e) {
      final closed =
          e.code == DbError.preseasonClosed || e.message.contains('cerrada');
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
    ref.watch(tickProvider); // el cierre se actualiza solo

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

    final theme = Theme.of(context);
    final locked = !DateTime.now().isBefore(s.startsAt);
    final championSelected = _champion != null && _playoffs.contains(_champion);
    final canSave =
        !locked &&
        !_saving &&
        _playoffs.length == _playoffSlots &&
        championSelected;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: locked
              ? theme.colorScheme.errorContainer
              : theme.colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              locked
                  ? 'La pretemporada está cerrada. Tus elecciones ya no se '
                        'pueden cambiar.'
                  : 'Cierra el ${formatDateTimeEs(s.startsAt)} '
                        '(${formatRemaining(s.startsAt.difference(DateTime.now()))}). '
                        'Puedes editar tus elecciones hasta entonces.',
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Campeón: +10 puntos · Cada equipo de playoffs acertado: +2',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 24),
        Text(
          '1. Equipos de playoffs (${_playoffs.length}/$_playoffSlots)',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 140,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.95,
          ),
          itemCount: list.length,
          itemBuilder: (context, i) => _TeamTile(
            team: list[i],
            selected: _playoffs.contains(list[i].id),
            enabled: !locked,
            onTap: () => _toggle(list[i]),
          ),
        ),
        const SizedBox(height: 24),
        Text('2. Campeón del split', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        if (_playoffs.isEmpty)
          Text(
            'Elige primero los equipos de playoffs.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in list.where((t) => _playoffs.contains(t.id)))
                ChoiceChip(
                  avatar: SizedBox(
                    width: 24,
                    height: 24,
                    child: AssetPic(t.logoAsset),
                  ),
                  label: Text(t.name),
                  selected: _champion == t.id,
                  onSelected: locked
                      ? null
                      : (_) => setState(() => _champion = t.id),
                ),
            ],
          ),
        if (!locked && _playoffs.length < _playoffSlots) ...[
          const SizedBox(height: 12),
          Text(
            'Selecciona 6 equipos de playoffs para continuar.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ] else if (!locked && !championSelected) ...[
          const SizedBox(height: 12),
          Text(
            'Marca el campeón entre los 6 equipos para activar el guardado.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 32),
        FilledButton.icon(
          onPressed: canSave ? _save : null,
          icon: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save),
          label: Text(_saving ? 'Guardando...' : 'Guardar elecciones'),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _TeamTile extends StatelessWidget {
  const _TeamTile({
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
    return Card(
      clipBehavior: Clip.antiAlias,
      color: selected ? scheme.primaryContainer : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? scheme.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Expanded(child: AssetPic(team.logoAsset)),
              const SizedBox(height: 6),
              Text(
                team.shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
