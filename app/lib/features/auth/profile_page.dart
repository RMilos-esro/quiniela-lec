import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/supabase/supabase_client.dart';
import 'auth_providers.dart';
import 'auth_service.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = supabase.auth.currentUser;
    final adminStatus = ref.watch(isAdminProvider);
    final isAdmin = adminStatus.asData?.value == true;

    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FutureBuilder<String?>(
                  future: _loadUsername(),
                  builder: (context, snap) {
                    final String text;
                    if (snap.hasError) {
                      text = 'No se pudo cargar el perfil';
                    } else if (snap.connectionState != ConnectionState.done) {
                      text = 'Cargando…';
                    } else {
                      text = snap.data ?? 'Sin perfil';
                    }
                    return Text(
                      text,
                      style: Theme.of(context).textTheme.headlineSmall,
                    );
                  },
                ),
                const SizedBox(height: 8),
                Text(user?.email ?? ''),
                if (adminStatus.hasError) ...[
                  const SizedBox(height: 8),
                  Text(
                    'No se pudo comprobar el acceso de administrador.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                if (isAdmin) ...[
                  FilledButton.tonalIcon(
                    onPressed: () => context.push('/admin'),
                    icon: const Icon(Icons.admin_panel_settings_outlined),
                    label: const Text('Panel de administración'),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton.icon(
                  onPressed: signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
