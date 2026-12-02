import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/db_errors.dart';
import '../../core/supabase/supabase_client.dart';
import 'leagues_data.dart';

/// Pantalla a la que llega quien abre un enlace de invitacion (/join/CODIGO).
class JoinPage extends ConsumerStatefulWidget {
  const JoinPage({super.key, required this.code});

  final String code;

  @override
  ConsumerState<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends ConsumerState<JoinPage> {
  bool _busy = false;
  String? _error;

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final router = GoRouter.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final id = await ref.read(supabaseClientProvider).rpc(
        'join_league',
        params: {'p_code': widget.code},
      );
      // join_league devuelve null si el codigo no existe.
      if (id == null) {
        if (mounted) setState(() => _error = 'Código no válido.');
        return;
      }
      container.invalidate(myLeaguesProvider);
      if (mounted) router.go('/ligas/$id');
    } on PostgrestException catch (e) {
      if (mounted) setState(() => _error = joinErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Unirse a una liga')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.groups, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'Te han invitado a una liga',
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text('Código: ${widget.code}'),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _join,
                    child: Text(_busy ? 'Uniéndote…' : 'Unirme a la liga'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => context.go('/ligas'),
                    child: const Text('Ahora no'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
