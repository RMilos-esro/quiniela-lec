import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';

const _mobileRedirect = 'io.supabase.lecquiniela://login-callback/';

// En desarrollo web se usa un puerto fijo: flutter run -d chrome --web-port=3000
const _webDevRedirect = 'http://localhost:3000/';

Future<bool> signInWithGoogle() {
  // Web en produccion: null -> Supabase usa el "Site URL" configurado.
  final String? redirectTo = kIsWeb
      ? (kDebugMode ? _webDevRedirect : null)
      : _mobileRedirect;

  return supabase.auth.signInWithOAuth(
    OAuthProvider.google,
    redirectTo: redirectTo,
  );
}

Future<void> signOut() => supabase.auth.signOut();
