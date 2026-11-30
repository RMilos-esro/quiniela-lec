import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/widgets/error_retry.dart';
import '../../core/widgets/profile_action.dart';
import 'leagues_data.dart';

class LeaguesPage extends ConsumerWidget {
  const LeaguesPage({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (ctx) => const _CreateLeagueDialog(),
    );
    if (result == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      final id = await ref.read(supabaseClientProvider).rpc(
        'create_league',
        params: {'p_name': result.$1, 'p_description': result.$2},
      );
      ref.invalidate(myLeaguesProvider);
      router.go('/ligas/$id');
    } on PostgrestException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _join(BuildContext context, WidgetRef ref) async {
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => const _JoinDialog(),
    );
    if (code == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      final id = await ref.read(supabaseClientProvider).rpc(
        'join_league',
        params: {'p_code': code},
      );
      ref.invalidate(myLeaguesProvider);
      router.go('/ligas/$id');
    } on PostgrestException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.message.contains('codigo') ? 'Código no válido.' : e.message,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leagues = ref.watch(myLeaguesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ligas'),
        actions: const [ProfileAction()],
      ),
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
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _create(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text('Crear liga'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _join(context, ref),
                      icon: const Icon(Icons.login),
                      label: const Text('Unirme'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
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
                      leading: const Icon(Icons.groups),
                      title: Text(l.name),
                      subtitle: Text(l.description ?? 'Código: ${l.inviteCode}'),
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
              ? () => Navigator.pop(
                    context,
                    (_name.text.trim(), _description.text.trim()),
                  )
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
          onPressed: valid ? () => Navigator.pop(context, _code.text.trim()) : null,
          child: const Text('Unirme'),
        ),
      ],
    );
  }
}
