import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/db_errors.dart';
import '../../core/supabase/supabase_client.dart';
import '../leagues/leagues_data.dart';

final _autoName = RegExp(r'^user_[0-9a-f]{8,24}$');

/// Si el usuario aún tiene el alias automático (user_xxxxxxxx), le pide
/// elegir un nombre. No hace nada si ya lo cambió.
Future<void> promptUsernameIfDefault(
  BuildContext context,
  WidgetRef ref,
) async {
  final uid = supabase.auth.currentUser?.id;
  if (uid == null) return;
  String? name;
  try {
    final row = await supabase
        .from('profiles')
        .select('username')
        .eq('id', uid)
        .maybeSingle();
    name = row?['username'] as String?;
  } catch (_) {
    return;
  }
  if (name == null || !_autoName.hasMatch(name) || !context.mounted) return;

  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ChooseNameDialog(uid: uid),
  );
  if (saved == true) {
    ref.invalidate(globalLeaderboardProvider);
    ref.invalidate(leagueLeaderboardProvider);
    ref.invalidate(leaguePicksProvider);
  }
}

class _ChooseNameDialog extends StatefulWidget {
  const _ChooseNameDialog({required this.uid});

  final String uid;

  @override
  State<_ChooseNameDialog> createState() => _ChooseNameDialogState();
}

class _ChooseNameDialogState extends State<_ChooseNameDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await supabase
          .from('profiles')
          .update({'username': _controller.text.trim()})
          .eq('id', widget.uid);
    } on PostgrestException catch (e) {
      error = e.code == DbError.uniqueViolation
          ? 'Ese nombre ya está en uso.'
          : 'No se pudo guardar: ${e.message}';
    } catch (_) {
      error = 'No se pudo guardar. Inténtalo de nuevo.';
    }
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final len = _controller.text.trim().length;
    final valid = len >= 3 && len <= 30;
    return AlertDialog(
      title: const Text('Elige tu nombre'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 30,
        onChanged: (_) => setState(() => _error = null),
        onSubmitted: (_) {
          if (valid && !_busy) _save();
        },
        decoration: InputDecoration(
          helperText:
              'Entre 3 y 30 caracteres. Lo verán todos en los rankings. '
              'Puedes cambiarlo luego en tu perfil.',
          helperMaxLines: 3,
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Más tarde'),
        ),
        FilledButton(
          onPressed: valid && !_busy ? _save : null,
          child: Text(_busy ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}
