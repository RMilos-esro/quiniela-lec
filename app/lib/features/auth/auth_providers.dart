import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';

/// Id del usuario con sesion (o null). Los datos personales dependen de este
/// proveedor para refrescarse al cambiar de cuenta.
final authUserIdProvider = StreamProvider<String?>((ref) {
  final auth = ref.watch(supabaseClientProvider).auth;
  final controller = StreamController<String?>();
  controller.add(auth.currentUser?.id);
  final sub = auth.onAuthStateChange.listen(
    (event) => controller.add(event.session?.user.id),
    onError: controller.addError,
  );
  // Al desechar el proveedor se corta la suscripcion de inmediato (con un
  // `await for` dentro de un async* seguia viva hasta el siguiente evento).
  ref.onDispose(() {
    sub.cancel();
    controller.close();
  });
  return controller.stream.distinct();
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
