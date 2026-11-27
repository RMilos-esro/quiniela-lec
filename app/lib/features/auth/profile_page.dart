import 'package:flutter/material.dart';

import '../../core/supabase/supabase_client.dart';
import 'auth_service.dart';

class ProfilePage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final user = supabase.auth.currentUser;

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
                const SizedBox(height: 24),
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
