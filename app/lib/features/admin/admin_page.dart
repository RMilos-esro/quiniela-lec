import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/config/app_config.dart';
import '../../core/utils/date_format.dart';
import '../../core/widgets/asset_image.dart';
import '../../core/widgets/error_retry.dart';
import '../auth/auth_providers.dart';
import '../leagues/leagues_data.dart';
import '../predictions/predictions_data.dart';
import '../schedule/schedule_data.dart';
import '../schedule/series_tile.dart';
import '../teams/teams_data.dart';

/// Panel de administracion: introducir resultados y editar fecha o equipos.
/// La interfaz solo oculta el panel; los permisos los comprueba el servidor.
class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admin = ref.watch(isAdminProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Administración')),
      body: admin.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: 'No se pudo comprobar tu perfil.',
          onRetry: () => ref.invalidate(isAdminProvider),
        ),
        data: (ok) => ok
            ? const _AdminBody()
            : const Center(child: Text('No tienes permisos de administrador.')),
      ),
    );
  }
}

class _AdminBody extends ConsumerWidget {
  const _AdminBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seriesAsync = ref.watch(seriesProvider);
    final teams = ref.watch(teamsByIdProvider);
    final titleStyle = Theme.of(context).textTheme.titleMedium;

    return seriesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => ErrorRetry(
        message: 'No se pudieron cargar las series.',
        onRetry: () => retryFromSplit(ref),
      ),
      data: (all) {
        final pending = all.where((s) => !s.isFinished).toList();
        final done = all.where((s) => s.isFinished).toList().reversed.toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Al terminar el split, selecciona al campeón y los '
                      'seis equipos clasificados a playoffs.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    const _ScorePreseasonButton(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Pendientes (${pending.length})', style: titleStyle),
            const SizedBox(height: 8),
            for (final s in pending)
              SeriesTile(
                series: s,
                teams: teams,
                onTap: () => _showActions(context, ref, s, teams),
              ),
            const SizedBox(height: 24),
            Text('Con resultado (${done.length})', style: titleStyle),
            const SizedBox(height: 8),
            for (final s in done)
              SeriesTile(
                series: s,
                teams: teams,
                onTap: () => _showActions(context, ref, s, teams),
              ),
          ],
        );
      },
    );
  }

  Future<void> _showActions(
    BuildContext context,
    WidgetRef ref,
    Series s,
    Map<String, Team> teams,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.scoreboard_outlined),
              title: const Text('Introducir resultado'),
              enabled: s.teamAId != null && s.teamBId != null,
              onTap: () => Navigator.pop(ctx, 'result'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_calendar),
              title: const Text('Editar fecha y equipos'),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            if (s.isFinished)
              ListTile(
                leading: const Icon(Icons.undo),
                title: const Text('Borrar resultado'),
                onTap: () => Navigator.pop(ctx, 'clear'),
              ),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;

    switch (action) {
      case 'result':
        await _enterResult(context, ref, s, teams);
      case 'edit':
        await _edit(context, ref, s, teams);
      case 'clear':
        await _clear(context, ref, s);
    }
  }

  Future<void> _enterResult(
    BuildContext context,
    WidgetRef ref,
    Series s,
    Map<String, Team> teams,
  ) async {
    final result = await showDialog<(int, int)>(
      context: context,
      builder: (ctx) => _ResultDialog(series: s, teams: teams),
    );
    if (result == null || !context.mounted) return;
    await _rpc(context, ref, 'admin_set_result', {
      'p_series': s.id,
      'p_score_a': result.$1,
      'p_score_b': result.$2,
    }, 'Resultado guardado.');
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Series s,
    Map<String, Team> teams,
  ) async {
    final result = await showDialog<(DateTime, String?, String?)>(
      context: context,
      builder: (ctx) => _EditDialog(series: s, teams: teams.values.toList()),
    );
    if (result == null || !context.mounted) return;
    await _rpc(context, ref, 'admin_update_series', {
      'p_series': s.id,
      'p_scheduled_at': result.$1.toUtc().toIso8601String(),
      'p_team_a': result.$2,
      'p_team_b': result.$3,
    }, 'Serie actualizada.');
  }

  Future<void> _clear(BuildContext context, WidgetRef ref, Series s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar el resultado?'),
        content: const Text('La serie volverá a estar pendiente.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _rpc(context, ref, 'admin_clear_result', {
      'p_series': s.id,
    }, 'Resultado borrado.');
  }

  Future<void> _rpc(
    BuildContext context,
    WidgetRef ref,
    String fn,
    Map<String, dynamic> params,
    String okMessage,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final client = ref.read(supabaseClientProvider);
    try {
      await client.rpc(fn, params: params);
      container.invalidate(seriesProvider);
      container.invalidate(standingsProvider);
      messenger.showSnackBar(SnackBar(content: Text(okMessage)));
    } on PostgrestException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo completar la acción.')),
      );
    }
  }
}

class _ScorePreseasonButton extends ConsumerStatefulWidget {
  const _ScorePreseasonButton();

  @override
  ConsumerState<_ScorePreseasonButton> createState() =>
      _ScorePreseasonButtonState();
}

class _ScorePreseasonButtonState extends ConsumerState<_ScorePreseasonButton> {
  bool _busy = false;

  Future<void> _score({bool championOnly = false}) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final split = await ref.read(currentSplitProvider.future);
      final roster = await ref.read(rostersProvider.future);
      final teamsById = {for (final entry in roster) entry.team.id: entry.team};
      final teams = teamsById.values.toList()
        ..sort((a, b) => a.name.compareTo(b.name));

      if (!mounted) return;
      final selection = await showDialog<_PreseasonScoreSelection>(
        context: context,
        builder: (context) =>
            _PreseasonScoreDialog(teams: teams, championOnly: championOnly),
      );
      if (!mounted || selection == null) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('¿Puntuar la pretemporada?'),
          content: Text(
            'Split: ${split.name}\n'
            'Campeón: ${teamsById[selection.championId]?.name ?? 'sin asignar todavía'}\n'
            '${selection.playoffIds.isEmpty ? '' : 'Playoffs: ${selection.playoffIds.map((id) => teamsById[id]?.name ?? id).join(', ')}\n'}\n'
            '${selection.playoffIds.isEmpty
                ? 'Solo se recalcularán los puntos del campeón; los puntos de playoffs no cambiarán.'
                : selection.championId == null
                ? 'Solo se recalcularán los puntos de playoffs; los puntos del campeón no cambiarán.'
                : 'Se recalcularán los puntos de pretemporada de todos los usuarios.'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Puntuar'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;

      await ref
          .read(supabaseClientProvider)
          .rpc(
            'admin_score_preseason',
            params: {
              'p_split': split.id,
              'p_champion': selection.championId,
              'p_playoffs': selection.playoffIds.isEmpty
                  ? null
                  : selection.playoffIds,
            },
          );
      container.invalidate(myPointsProvider);
      container.invalidate(globalLeaderboardProvider);
      container.invalidate(myGlobalRankProvider);
      container.invalidate(leagueLeaderboardProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Pretemporada puntuada.')),
      );
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo puntuar: ${error.message}')),
      );
    } on Exception catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo puntuar: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      FilledButton.icon(
        onPressed: _busy ? null : _score,
        icon: _busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.calculate_outlined),
        label: Text(_busy ? 'Puntuando...' : 'Puntuar pretemporada'),
      ),
      OutlinedButton.icon(
        onPressed: _busy ? null : () => _score(championOnly: true),
        icon: const Icon(Icons.emoji_events_outlined),
        label: const Text('Puntuar campeón'),
      ),
    ],
  );
}

class _PreseasonScoreSelection {
  const _PreseasonScoreSelection(this.championId, this.playoffIds);

  final String? championId;
  final List<String> playoffIds;
}

class _PreseasonScoreDialog extends StatefulWidget {
  const _PreseasonScoreDialog({required this.teams, this.championOnly = false});

  final List<Team> teams;
  final bool championOnly;

  @override
  State<_PreseasonScoreDialog> createState() => _PreseasonScoreDialogState();
}

class _PreseasonScoreDialogState extends State<_PreseasonScoreDialog> {
  final Set<String> _playoffs = {};
  String? _championId;

  void _toggle(String teamId, bool selected) {
    setState(() {
      if (selected) {
        _playoffs.add(teamId);
      } else {
        _playoffs.remove(teamId);
        if (_championId == teamId) _championId = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final validSelection = widget.championOnly
        ? _championId != null
        : _playoffs.length == kPlayoffSlots;

    return AlertDialog(
      title: Text(
        widget.championOnly
            ? 'Campeón del split'
            : 'Resultado real de playoffs',
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!widget.championOnly) ...[
                Text(
                  'Equipos clasificados (${_playoffs.length}/$kPlayoffSlots)',
                ),
                for (final team in widget.teams)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: SizedBox(
                      width: 32,
                      height: 32,
                      child: AssetPic(team.logoAsset),
                    ),
                    title: Text(team.name),
                    value: _playoffs.contains(team.id),
                    onChanged:
                        _playoffs.contains(team.id) ||
                            _playoffs.length < kPlayoffSlots
                        ? (selected) => _toggle(team.id, selected ?? false)
                        : null,
                  ),
              ],
              const SizedBox(height: 8),
              Text(
                'Campeón (${_championId == null ? 'sin elegir' : 'elegido'})',
              ),
              RadioGroup<String>(
                groupValue: _championId,
                onChanged: (id) => setState(() => _championId = id),
                child: Column(
                  children: [
                    for (final team in widget.teams.where(
                      (team) =>
                          widget.championOnly || _playoffs.contains(team.id),
                    ))
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        title: Text(team.name),
                        value: team.id,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: validSelection
              ? () => Navigator.pop(
                  context,
                  _PreseasonScoreSelection(
                    _championId,
                    widget.championOnly ? const [] : _playoffs.toList(),
                  ),
                )
              : null,
          child: const Text('Continuar'),
        ),
      ],
    );
  }
}

class _ResultDialog extends StatefulWidget {
  const _ResultDialog({required this.series, required this.teams});

  final Series series;
  final Map<String, Team> teams;

  @override
  State<_ResultDialog> createState() => _ResultDialogState();
}

class _ResultDialogState extends State<_ResultDialog> {
  (int, int)? _selected;

  @override
  Widget build(BuildContext context) {
    final s = widget.series;
    final a = widget.teams[s.teamAId]?.shortName ?? 'A';
    final b = widget.teams[s.teamBId]?.shortName ?? 'B';
    final need = s.winsNeeded;
    final options = <(int, int)>[
      for (var l = 0; l < need; l++) (need, l), // gana A
      for (var l = 0; l < need; l++) (l, need), // gana B
    ];

    return AlertDialog(
      title: Text('$a vs $b'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in options)
              ListTile(
                selected: _selected == o,
                title: Text(
                  o.$1 > o.$2
                      ? '$a gana ${o.$1}-${o.$2}'
                      : '$b gana ${o.$2}-${o.$1}',
                ),
                trailing: _selected == o ? const Icon(Icons.check) : null,
                onTap: () => setState(() => _selected = o),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _selected == null
              ? null
              : () => Navigator.pop(context, _selected),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.series, required this.teams});

  final Series series;
  final List<Team> teams;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late DateTime _when = widget.series.scheduledAt.toLocal();
  late String? _teamA = widget.series.teamAId;
  late String? _teamB = widget.series.teamBId;

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime(2026),
      lastDate: DateTime(2028),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    if (time == null || !mounted) return;
    setState(() {
      _when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Widget _teamMenu(
    String label,
    String? value,
    ValueChanged<String?> onChanged,
  ) {
    return DropdownMenu<String>(
      width: 260,
      label: Text(label),
      initialSelection: value,
      dropdownMenuEntries: [
        for (final t in widget.teams)
          DropdownMenuEntry(value: t.id, label: t.name),
      ],
      onSelected: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final repeated = _teamA != null && _teamA == _teamB;
    return AlertDialog(
      title: const Text('Editar serie'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(formatDateTimeEs(_when)),
              subtitle: const Text('Hora de tu dispositivo'),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickDateTime,
            ),
            const SizedBox(height: 8),
            _teamMenu('Equipo A', _teamA, (v) => setState(() => _teamA = v)),
            const SizedBox(height: 12),
            _teamMenu('Equipo B', _teamB, (v) => setState(() => _teamB = v)),
            if (repeated)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Los dos equipos no pueden ser el mismo.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: repeated
              ? null
              : () => Navigator.pop(context, (_when, _teamA, _teamB)),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
