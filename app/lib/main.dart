import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'core/router/app_router.dart';
import 'core/supabase/supabase_client.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Errores no capturados: aqui se enchufaria Sentry/Crashlytics si algun dia
  // se usa. Por ahora al menos quedan en el log y no tumban la app.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('FlutterError: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Unhandled error: $error\n$stack');
    return true;
  };
  usePathUrlStrategy(); // URLs sin '#' en web
  try {
    await initializeSupabaseFromEnvironment();
  } on StateError catch (error) {
    debugPrint('Supabase startup configuration error: $error');
    runApp(const _StartupConfigurationErrorApp());
    return;
  }
  runApp(const ProviderScope(child: QuinielaApp()));
}

class _StartupConfigurationErrorApp extends StatelessWidget {
  const _StartupConfigurationErrorApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Quiniela LEC',
    theme: AppTheme.darkTheme,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Falta configurar la conexión con Supabase.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'En Cloudflare Pages define SUPABASE_URL y '
                'SUPABASE_PUBLISHABLE_KEY (o SUPABASE_ANON_KEY) en las '
                'variables de build y vuelve a desplegar.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class QuinielaApp extends ConsumerWidget {
  const QuinielaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Quiniela LEC',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
