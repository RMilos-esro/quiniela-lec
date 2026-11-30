import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';

const _mobileRedirect = 'io.supabase.lecquiniela://login-callback/';

// En desarrollo web se usa un puerto fijo: flutter run -d chrome --web-port=3000
const _webDevOrigin = 'http://localhost:3000';

/// [next] es una ruta de la app (por ejemplo '/join/ABC123') a la que volver
/// despues del login. Solo se conserva en web; en movil se vuelve al inicio.
Future<bool> signInWithGoogle({String? next}) {
  final String? redirectTo;
  if (kIsWeb) {
    final origin = kDebugMode ? _webDevOrigin : Uri.base.origin;
    if (next != null) {
      redirectTo = '$origin$next';
    } else {
      // Produccion sin ruta: null -> Supabase usa el "Site URL" configurado.
      redirectTo = kDebugMode ? '$origin/' : null;
    }
  } else {
    redirectTo = _mobileRedirect;
  }

  return supabase.auth.signInWithOAuth(
    OAuthProvider.google,
    redirectTo: redirectTo,
  );
}

Future<void> signOut() => supabase.auth.signOut();
