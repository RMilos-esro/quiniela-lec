import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/db_errors.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/widgets/hud.dart';
import '../../core/widgets/legal_notice.dart';
import '../leagues/leagues_data.dart';
import '../predictions/predictions_data.dart';
import 'auth_providers.dart';
import 'auth_service.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  late Future<String?> _username = _loadUsername();

  Future<String?> _loadUsername() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return null;
    final row = await supabase
        .from('profiles')
        .select('username')
        .eq('id', uid)
        .maybeSingle();
    return row?['username'] as String?;
  }

  Future<void> _editUsername(String current) async {
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => _UsernameDialog(initial: current),
    );
    if (name == null || name == current || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await supabase
          .from('profiles')
          .update({'username': name})
          .eq('id', supabase.auth.currentUser!.id);
      container.invalidate(globalLeaderboardProvider);
      container.invalidate(myGlobalRankProvider);
      container.invalidate(leagueLeaderboardProvider);
      container.invalidate(leaguePicksProvider);
      if (mounted) setState(() => _username = _loadUsername());
      messenger.showSnackBar(
        const SnackBar(content: Text('Nombre actualizado.')),
      );
    } on PostgrestException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.code == DbError.uniqueViolation
                ? 'Ese nombre ya está en uso.'
                : 'No se pudo cambiar el nombre: ${e.message}',
          ),
        ),
      );
    }
  }

  /// Borra los datos del usuario y su cuenta (funcion delete_my_account en SQL).
  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar tu cuenta?'),
        content: const Text(
          'Se borrarán tu perfil, tus predicciones y tus puntos. No se puede '
          'deshacer. Las ligas que hayas creado pasarán al miembro más antiguo '
          '(o se eliminarán si estás solo).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await supabase.rpc('delete_my_account');
    } on PostgrestException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo eliminar la cuenta: ${e.message}')),
      );
      return;
    }
    // La cuenta ya no existe en el servidor: cierre de sesion solo local.
    try {
      await supabase.auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
  }

  /// Solo en modo debug: copia el token de sesion para las pruebas de seguridad.
  Future<void> _copyDebugToken() async {
    final messenger = ScaffoldMessenger.of(context);
    final token = supabase.auth.currentSession?.accessToken;
    if (token == null) return;
    await Clipboard.setData(ClipboardData(text: token));
    messenger.showSnackBar(
      const SnackBar(content: Text('Token copiado (no lo compartas).')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = supabase.auth.currentUser;
    final isAdmin = ref
        .watch(isAdminProvider)
        .when(
          data: (v) => v,
          loading: () => false,
          error: (error, stack) => false,
        );
    final points = ref
        .watch(myPointsProvider)
        .when<int?>(
          data: (p) => p.total,
          loading: () => null,
          error: (error, stack) => null,
        );
    final mine = ref
        .watch(myGlobalRankProvider)
        .when<MyGlobalRank?>(
          data: (r) => r,
          loading: () => null,
          error: (error, stack) => null,
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FutureBuilder<String?>(
                    future: _username,
                    builder: (context, snap) {
                      final style = theme.textTheme.headlineSmall;
                      if (snap.hasError) {
                        return Text(
                          'No se pudo cargar el perfil',
                          style: style,
                        );
                      }
                      if (snap.connectionState != ConnectionState.done) {
                        return Text('Cargando…', style: style);
                      }
                      final name = snap.data ?? 'Sin perfil';
                      return Column(
                        children: [
                          InitialsAvatar(name, size: 88),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(child: Text(name, style: style)),
                              if (snap.data != null)
                                IconButton(
                                  tooltip: 'Cambiar nombre',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _editUsername(name),
                                ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  Text(
                    'Este nombre se ve en los rankings.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(user?.email ?? ''),
                  const SizedBox(height: 20),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          _ProfileStat(
                            'PUNTOS',
                            points?.toString() ?? '…',
                            color: theme.colorScheme.primary,
                          ),
                          _ProfileStat(
                            'POSICIÓN',
                            mine == null ? '—' : '#${mine.rank}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (isAdmin) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: () => context.push('/admin'),
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                        label: const Text('Panel de administración'),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  OutlinedButton.icon(
                    onPressed: signOut,
                    icon: const Icon(Icons.logout),
                    label: const Text('Cerrar sesión'),
                  ),
                  if (!isAdmin) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _deleteAccount,
                      icon: const Icon(Icons.delete_forever_outlined),
                      label: const Text('Eliminar mi cuenta'),
                    ),
                  ],
                  if (kDebugMode) ...[
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: _copyDebugToken,
                      icon: const Icon(Icons.bug_report_outlined),
                      label: const Text('Copiar token (solo depuración)'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Theme(
                    data: theme.copyWith(dividerColor: Colors.transparent),
                    child: const ExpansionTile(
                      title: Text('Acerca de'),
                      childrenPadding: EdgeInsets.only(bottom: 12),
                      children: [LegalNotice()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.headlineMedium?.copyWith(color: color),
          ),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _UsernameDialog extends StatefulWidget {
  const _UsernameDialog({required this.initial});

  final String initial;

  @override
  State<_UsernameDialog> createState() => _UsernameDialogState();
}

class _UsernameDialogState extends State<_UsernameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = _controller.text.trim();
    final valid = name.length >= 3 && name.length <= 30;
    return AlertDialog(
      title: const Text('Nombre de usuario'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 30,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          helperText:
              'Entre 3 y 30 caracteres. Lo verán todos en los rankings.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.pop(context, name) : null,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
