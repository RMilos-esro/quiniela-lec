import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/db_errors.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import 'leagues_data.dart';
import '../../core/config/app_config.dart';
import '../../core/widgets/hud.dart';

class LeaguesPage extends ConsumerStatefulWidget {
  const LeaguesPage({super.key});

  @override
  ConsumerState<LeaguesPage> createState() => _LeaguesPageState();
}

class _LeaguesPageState extends ConsumerState<LeaguesPage> {
  /// Mientras hay un dialogo abierto o una llamada en curso se ignoran los
  /// toques (un doble toque creaba dos ligas).
  bool _busy = false;

  Future<void> _create() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await showDialog<(String, String)>(
        context: context,
        builder: (ctx) => const _CreateLeagueDialog(),
      );
      if (result == null || !mounted) return;

      final messenger = ScaffoldMessenger.of(context);
      final router = GoRouter.of(context);
      final container = ProviderScope.containerOf(context, listen: false);
      final client = ref.read(supabaseClientProvider);
      try {
        final id = await client.rpc(
          'create_league',
          params: {'p_name': result.$1, 'p_description': result.$2},
        );
        container.invalidate(myLeaguesProvider);
        if (mounted) router.go('/ligas/$id');
      } on PostgrestException catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final code = await showDialog<String>(
        context: context,
        builder: (ctx) => const _JoinDialog(),
      );
      if (code == null || !mounted) return;

      final messenger = ScaffoldMessenger.of(context);
      final router = GoRouter.of(context);
      final container = ProviderScope.containerOf(context, listen: false);
      final client = ref.read(supabaseClientProvider);
      try {
        // join_league devuelve null si el codigo no existe (no lanza error).
        final id = await client.rpc('join_league', params: {'p_code': code});
        if (id == null) {
          messenger.showSnackBar(
            const SnackBar(content: Text('Código no válido.')),
          );
          return;
        }
        container.invalidate(myLeaguesProvider);
        if (mounted) router.go('/ligas/$id');
      } on PostgrestException catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(joinErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final leagues = ref.watch(myLeaguesProvider);

    return Scaffold(
      appBar: AppBar(actions: const [ProfileAction()]),
      body: leagues.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: 'No se pudieron cargar tus ligas.',
          onRetry: () => ref.invalidate(myLeaguesProvider),
        ),
        data: (list) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myLeaguesProvider);
            await ref.read(myLeaguesProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              const ScreenHeadline(
                kicker: 'LEC · $kSeasonLabel',
                title: 'Ligas',
              ),
              const SizedBox(height: 8),
              if (list.isEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _create,
                        icon: const Icon(Icons.add),
                        label: const Text('Crear liga'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _join,
                        icon: const Icon(Icons.login),
                        label: const Text('Unirme'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (list.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Todavía no estás en ninguna liga. Crea una e invita a '
                      'tus amigos con el código, o únete con el código que te '
                      'hayan pasado.',
                    ),
                  ),
                )
              else
                for (final l in list)
                  Card(
                    child: ListTile(
                      leading: InitialsAvatar(l.name),
                      title: Text(l.name),
                      subtitle: Text(
                        l.description ?? 'Código: ${l.inviteCode}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go('/ligas/${l.id}'),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateLeagueDialog extends StatefulWidget {
  const _CreateLeagueDialog();

  @override
  State<_CreateLeagueDialog> createState() => _CreateLeagueDialogState();
}

class _CreateLeagueDialogState extends State<_CreateLeagueDialog> {
  final _name = TextEditingController();
  final _description = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _name.text.trim().length >= 3;
    return AlertDialog(
      title: const Text('Crear liga'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 40,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Nombre de la liga'),
          ),
          TextField(
            controller: _description,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Descripción (opcional)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: valid
              ? () => Navigator.pop(context, (
                  _name.text.trim(),
                  _description.text.trim(),
                ))
              : null,
          child: const Text('Crear'),
        ),
      ],
    );
  }
}

class _JoinDialog extends StatefulWidget {
  const _JoinDialog();

  @override
  State<_JoinDialog> createState() => _JoinDialogState();
}

class _JoinDialogState extends State<_JoinDialog> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _code.text.trim().isNotEmpty;
    return AlertDialog(
      title: const Text('Unirme a una liga'),
      content: TextField(
        controller: _code,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Código de invitación'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: valid
              ? () => Navigator.pop(context, _code.text.trim())
              : null,
          child: const Text('Unirme'),
        ),
      ],
    );
  }
}
