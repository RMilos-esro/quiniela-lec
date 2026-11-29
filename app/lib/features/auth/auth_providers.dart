import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';

/// Id del usuario con sesion (o null). Los datos personales dependen de este
/// proveedor para refrescarse al cambiar de cuenta.
final authUserIdProvider = StreamProvider<String?>((ref) async* {
  final auth = ref.watch(supabaseClientProvider).auth;
  String? last = auth.currentUser?.id;
  yield last;
  await for (final event in auth.onAuthStateChange) {
    final id = event.session?.user.id;
    if (id != last) {
      last = id;
      yield id;
    }
  }
});

/// Si el usuario actual es administrador (columna profiles.is_admin).
/// Solo sirve para mostrar u ocultar el panel: los permisos reales los
/// comprueba el servidor en cada funcion de administracion.
final isAdminProvider = FutureProvider<bool>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final uid = await ref.watch(authUserIdProvider.future);
  if (uid == null) return false;
  final row = await client
      .from('profiles')
      .select('is_admin')
      .eq('id', uid)
      .maybeSingle();
  return (row?['is_admin'] as bool?) ?? false;
});
