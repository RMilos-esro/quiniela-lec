import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);
const _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> initializeSupabaseFromEnvironment() async {
  final key = _supabasePublishableKey.isNotEmpty
      ? _supabasePublishableKey
      : _supabaseAnonKey;

  if (_supabaseUrl.isEmpty || key.isEmpty) {
    throw StateError(
      'Set SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY (or '
      'SUPABASE_ANON_KEY) with --dart-define or --dart-define-from-file.',
    );
  }

  await Supabase.initialize(url: _supabaseUrl, publishableKey: key);
}

final supabase = Supabase.instance.client;

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => supabase,
);
