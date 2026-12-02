#!/usr/bin/env python3
"""Aplica los cambios de la v1.1 sobre los ficheros EXISTENTES del repo.

Uso (desde la raiz del repo, despues de copiar la carpeta quiniela-v1.1 encima):
    python3 tools/apply_v1_1.py --dry-run     # solo comprueba
    python3 tools/apply_v1_1.py               # aplica

* Atomico: si alguna ancla no coincide, NO se modifica nada y se explica cual.
* Idempotente: se puede ejecutar dos veces; lo ya aplicado se salta.
* Tolera finales de linea CRLF.
* Si `dart` esta en el PATH, comprueba que cada fichero resultante se puede
  analizar sintacticamente antes de escribirlo.
"""
import pathlib, shutil, subprocess, sys, tempfile

ROOT = pathlib.Path('.')
DRY = '--dry-run' in sys.argv

# (ruta, [(ancla_vieja, texto_nuevo), ...])
EDITS = {}
def edit(path, *pairs):
    EDITS.setdefault(path, []).extend(pairs)

L = 'app/lib/'

# ------------------------------------------------------------ reintentos
edit(L + 'core/widgets/error_retry.dart',
 ("import 'package:flutter/material.dart';\n",
  "import 'package:flutter/material.dart';\n\nexport '../utils/retry.dart';\n"))

RETRY_ROSTERS = ("onRetry: () => ref.invalidate(rostersProvider),",
                 "onRetry: () => retryFromSplit(ref),")
RETRY_SERIES = ("onRetry: () => ref.invalidate(seriesProvider),",
                "onRetry: () => retryFromSplit(ref),")
edit(L + 'features/teams/teams_page.dart', RETRY_ROSTERS)
edit(L + 'features/teams/team_detail_page.dart', RETRY_ROSTERS)
edit(L + 'features/schedule/schedule_page.dart', RETRY_SERIES)

edit(L + 'features/teams/player_detail_page.dart',
 RETRY_ROSTERS,
 ("child: Text(season.competition),",
  "child: Text(competitionLabel(season.competition)),"),
 ("\n            selected!.competition,\n",
  "\n            competitionLabel(selected!.competition),\n"))

edit(L + 'features/teams/player_stats_data.dart',
 ("const playerStatsSeason = 2026;\n",
  """const playerStatsSeason = 2026;

const _competitionNames = {
  'EWC': 'Esports World Cup',
  'FST': 'First Stand',
  'MSI': 'Mid-Season Invitational',
  'WLDs': 'Worlds',
  'EM': 'EMEA Masters',
  'LFL': 'LFL (Francia)',
  'LCP': 'LCP (Pacifico)',
  'LCS': 'LCS (Norteamerica)',
  'LPL': 'LPL (China)',
  'LCKC': 'LCK Challengers',
  'CBLOL': 'CBLOL (Brasil)',
  'TCL': 'TCL (Turquia)',
  'KeSPA Cup': 'KeSPA Cup',
};

/// Codigo de competicion con su nombre cuando se conoce ('EWC · Esports World
/// Cup'). Los codigos sin entrada (DCGI, WSCI, AM, LES...) se muestran tal cual:
/// anade aqui su nombre cuando lo tengas claro.
String competitionLabel(String code) {
  final name = _competitionNames[code];
  return name == null || name == code ? code : '$code · $name';
}
"""),
 # La paginacion ya no depende de que PostgREST devuelva paginas de 500.
 ("  for (var start = 0; ; start += 500) {\n",
  "  var start = 0;\n  while (true) {\n"),
 ("    if (page.length < 500) break;\n",
  "    if (page.isEmpty) break;\n    start += page.length;\n"))

# ------------------------------------------------------------ inicio
edit(L + 'features/schedule/home_page.dart',
 RETRY_SERIES,
 ("import '../../core/widgets/asset_image.dart';\n",
  "import '../../core/config/app_config.dart';\nimport '../../core/widgets/asset_image.dart';\n"),
 ("    final scheme = Theme.of(context).colorScheme;\n",
  "    final scheme = Theme.of(context).colorScheme;\n"
  "    // Sin ninguna serie jugada no hay clasificados que resaltar.\n"
  "    final started = rows.any((r) => r.seriesW + r.seriesL > 0);\n"),
 ("color: i < 6 ? scheme.primary : Colors.transparent,",
  "color: started && i < kPlayoffSlots\n                        ? scheme.primary\n                        : Colors.transparent,"),
 ("'Los 6 primeros llegan a playoffs. Desempate aproximado: '",
  "'Los $kPlayoffSlots primeros llegan a playoffs. Desempate aproximado: '"))

# ------------------------------------------------------------ quiniela
edit(L + 'features/predictions/quiniela_page.dart',
 ("import '../../core/widgets/error_retry.dart';\n",
  "import '../../core/widgets/error_retry.dart';\nimport '../../core/widgets/keep_alive.dart';\n"),
 ("PredictionList(header: [_PointsCard(), _PreseasonCard()]),",
  "KeepAliveTab(\n              child: PredictionList(header: [_PointsCard(), _PreseasonCard()]),\n            ),"),
 ("onRetry: () => refreshPredictionData(ref),",
  "onRetry: () {\n          retryFromSplit(ref);\n          refreshPredictionData(ref);\n        },"),
 # Historial: no marcar fallo mientras los puntos aun estan cargando.
 ("points: bySeries[s.id] ?? 0,",
  "points: points.hasValue ? (bySeries[s.id] ?? 0) : null,"),
 ("final int points;", "final int? points;"),
 ("    final hit = points > 0;\n",
  "    final pending = p != null && points == null; // puntos aun sin cargar\n"
  "    final hit = (points ?? 0) > 0;\n"),
 ("              : hit\n              ? Icons.check_circle",
  "              : pending\n              ? Icons.hourglass_empty\n              : hit\n              ? Icons.check_circle"),
 ("trailing: p == null\n            ? null",
  "trailing: p == null || pending\n            ? null"))

edit(L + 'features/predictions/prediction_list.dart',
 ("onRetry: () => refreshPredictionData(ref),",
  "onRetry: () {\n          retryFromSplit(ref);\n          refreshPredictionData(ref);\n        },"))

edit(L + 'features/predictions/prediction_card.dart',
 ("import '../../core/supabase/supabase_client.dart';\n",
  "import '../../core/supabase/db_errors.dart';\nimport '../../core/supabase/supabase_client.dart';\n"),
 ("import '../../core/utils/date_format.dart';\n",
  "import '../../core/utils/date_format.dart';\nimport '../../core/utils/ticker.dart';\n"),
 ("class _PredictionCardState extends ConsumerState<PredictionCard> {",
  "class _PredictionCardState extends ConsumerState<PredictionCard>\n    with AutomaticKeepAliveClientMixin {"),
 ("  bool _saving = false;\n",
  "  bool _saving = false;\n\n"
  "  // Conserva lo elegido aunque la tarjeta salga de pantalla al desplazarse\n"
  "  // o se cambie de pestana antes de guardar.\n"
  "  @override\n  bool get wantKeepAlive => true;\n"),
 ("    setState(() => _saving = true);\n",
  "    final container = ProviderScope.containerOf(context, listen: false);\n"
  "    setState(() => _saving = true);\n"),
 ("      ref.invalidate(myPredictionsProvider);\n",
  "      container.invalidate(myPredictionsProvider);\n"),
 ("'user_id': client.auth.currentUser!.id,",
  "'user_id': client.auth.currentUser?.id,"),
 ("final closed = e.message.contains('cerradas');",
  "final closed =\n          e.code == DbError.predictionsClosed || e.message.contains('cerradas');"),
 ("    final s = widget.series;\n",
  "    super.build(context); // AutomaticKeepAliveClientMixin\n"
  "    ref.watch(tickProvider); // el cierre y la cuenta atras se actualizan solos\n"
  "    final s = widget.series;\n"))

# ------------------------------------------------------------ pretemporada
edit(L + 'features/preseason/preseason_page.dart',
 ("import '../../core/supabase/supabase_client.dart';\nimport '../../core/utils/date_format.dart';\n",
  "import '../../core/config/app_config.dart';\nimport '../../core/supabase/db_errors.dart';\n"
  "import '../../core/supabase/supabase_client.dart';\nimport '../../core/utils/date_format.dart';\n"
  "import '../../core/utils/ticker.dart';\n"),
 ("const _playoffSlots = 6;", "const _playoffSlots = kPlayoffSlots;"),
 ("  bool _saving = false;\n",
  "  bool _saving = false;\n\n"
  "  @override\n  void initState() {\n    super.initState();\n"
  "    // Copia las elecciones guardadas al estado local una sola vez, sin\n"
  "    // modificar estado dentro de build().\n"
  "    final current = ref.read(preseasonProvider);\n"
  "    if (current.hasValue) _loadFrom(current.requireValue);\n"
  "    ref.listenManual(preseasonProvider, (_, next) {\n"
  "      if (!_loaded && next.hasValue) {\n"
  "        setState(() => _loadFrom(next.requireValue));\n"
  "      }\n    });\n  }\n"),
 ("    _loadFrom(picks.requireValue);\n", ""),
 ("    setState(() => _saving = true);\n",
  "    final container = ProviderScope.containerOf(context, listen: false);\n"
  "    setState(() => _saving = true);\n"),
 ("      ref.invalidate(preseasonProvider);\n      messenger.showSnackBar(",
  "      container.invalidate(preseasonProvider);\n      messenger.showSnackBar("),
 ("'user_id': client.auth.currentUser!.id,",
  "'user_id': client.auth.currentUser?.id,"),
 ("final closed = e.message.contains('cerrada');",
  "final closed =\n          e.code == DbError.preseasonClosed || e.message.contains('cerrada');"),
 ("    final picks = ref.watch(preseasonProvider);\n",
  "    final picks = ref.watch(preseasonProvider);\n"
  "    ref.watch(tickProvider); // el cierre se actualiza solo\n"))

# ------------------------------------------------------------ admin
edit(L + 'features/admin/admin_page.dart',
 ("import '../../core/utils/date_format.dart';\n",
  "import '../../core/config/app_config.dart';\nimport '../../core/utils/date_format.dart';\n"),
 RETRY_SERIES,
 ("    final messenger = ScaffoldMessenger.of(context);\n    try {\n"
  "      await ref.read(supabaseClientProvider).rpc(fn, params: params);\n"
  "      ref.invalidate(seriesProvider);\n      ref.invalidate(standingsProvider);\n",
  "    final messenger = ScaffoldMessenger.of(context);\n"
  "    final container = ProviderScope.containerOf(context, listen: false);\n"
  "    final client = ref.read(supabaseClientProvider);\n    try {\n"
  "      await client.rpc(fn, params: params);\n"
  "      container.invalidate(seriesProvider);\n      container.invalidate(standingsProvider);\n"),
 ("    setState(() => _busy = true);\n    final messenger = ScaffoldMessenger.of(context);\n",
  "    setState(() => _busy = true);\n    final messenger = ScaffoldMessenger.of(context);\n"
  "    final container = ProviderScope.containerOf(context, listen: false);\n"),
 ("      ref.invalidate(myPointsProvider);\n      ref.invalidate(globalLeaderboardProvider);\n"
  "      ref.invalidate(leagueLeaderboardProvider);\n",
  "      container.invalidate(myPointsProvider);\n      container.invalidate(globalLeaderboardProvider);\n"
  "      container.invalidate(myGlobalRankProvider);\n      container.invalidate(leagueLeaderboardProvider);\n"),
 ("        _playoffs.length == 6 &&", "        _playoffs.length == kPlayoffSlots &&"),
 ("Text('Equipos clasificados (${_playoffs.length}/6)'),",
  "Text('Equipos clasificados (${_playoffs.length}/$kPlayoffSlots)'),"),
 ("onChanged: _playoffs.contains(team.id) || _playoffs.length < 6",
  "onChanged: _playoffs.contains(team.id) ||\n                          _playoffs.length < kPlayoffSlots"))

# ------------------------------------------------------------ ligas
edit(L + 'features/leagues/league_detail_page.dart',
 ("import '../../core/widgets/error_retry.dart';\n",
  "import '../../core/utils/ticker.dart';\nimport '../../core/widgets/error_retry.dart';\n"
  "import '../../core/widgets/keep_alive.dart';\n"),
 ("    final messenger = ScaffoldMessenger.of(context);\n    final router = GoRouter.of(context);\n    try {\n"
  "      await supabase.rpc(\n        isDelete ? 'delete_league' : 'leave_league',\n"
  "        params: {'p_league': league.id},\n      );\n      ref.invalidate(myLeaguesProvider);\n"
  "      router.go('/ligas');\n",
  "    final messenger = ScaffoldMessenger.of(context);\n    final router = GoRouter.of(context);\n"
  "    final container = ProviderScope.containerOf(context, listen: false);\n    try {\n"
  "      await supabase.rpc(\n        isDelete ? 'delete_league' : 'leave_league',\n"
  "        params: {'p_league': league.id},\n      );\n      container.invalidate(myLeaguesProvider);\n"
  "      if (context.mounted) router.go('/ligas');\n"),
 ("onRetry: () => ref.invalidate(leagueLeaderboardProvider(league.id)),",
  "onRetry: () => retryFromSplit(ref),"),
 ("onRetry: refresh,",
  "onRetry: () {\n          retryFromSplit(ref);\n          refresh();\n        },"),
 ("const PredictionList(header: [_PredictHint()]),",
  "const KeepAliveTab(child: PredictionList(header: [_PredictHint()])),"),
 ("    final pre = ref.watch(leaguePreseasonProvider(leagueId));\n",
  "    final pre = ref.watch(leaguePreseasonProvider(leagueId));\n"
  "    ref.watch(tickProvider); // 'closed' se recalcula solo al llegar la hora\n"),
 ("if (closed && rows.isEmpty)", "if (closed && pre.hasValue && rows.isEmpty)"),
 ("          for (final r in rows)\n",
  "          if (closed && pre.hasError)\n            ListTile(\n              dense: true,\n"
  "              title: const Text('No se pudo cargar la pretemporada.'),\n"
  "              trailing: TextButton(\n                onPressed: () =>\n"
  "                    ref.invalidate(leaguePreseasonProvider(leagueId)),\n"
  "                child: const Text('Reintentar'),\n              ),\n            ),\n"
  "          for (final r in rows)\n"))

edit(L + 'features/leagues/join_page.dart',
 ("import '../../core/supabase/supabase_client.dart';\n",
  "import '../../core/supabase/db_errors.dart';\nimport '../../core/supabase/supabase_client.dart';\n"),
 ("    final router = GoRouter.of(context);\n    try {\n",
  "    final router = GoRouter.of(context);\n"
  "    final container = ProviderScope.containerOf(context, listen: false);\n    try {\n"),
 ("      ref.invalidate(myLeaguesProvider);\n      router.go('/ligas/$id');\n"
  "    } on PostgrestException catch (e) {\n      if (mounted) {\n        setState(() {\n"
  "          _error =\n              e.message.contains('codigo') ? 'Código no válido.' : e.message;\n"
  "        });\n      }\n",
  "      // join_league devuelve null si el codigo no existe.\n"
  "      if (id == null) {\n        if (mounted) setState(() => _error = 'Código no válido.');\n        return;\n      }\n"
  "      container.invalidate(myLeaguesProvider);\n      if (mounted) router.go('/ligas/$id');\n"
  "    } on PostgrestException catch (e) {\n      if (mounted) setState(() => _error = joinErrorMessage(e));\n"))

# ------------------------------------------------------------ perfil
edit(L + 'features/auth/profile_page.dart',
 ("import '../../core/supabase/supabase_client.dart';\n",
  "import '../../core/supabase/db_errors.dart';\nimport '../../core/supabase/supabase_client.dart';\n"),
 ("    try {\n      await supabase\n          .from('profiles')\n          .update({'username': name})",
  "    final container = ProviderScope.containerOf(context, listen: false);\n    try {\n"
  "      await supabase\n          .from('profiles')\n          .update({'username': name})"),
 ("      ref.invalidate(globalLeaderboardProvider);\n      ref.invalidate(leagueLeaderboardProvider);\n"
  "      ref.invalidate(leaguePicksProvider);\n",
  "      container.invalidate(globalLeaderboardProvider);\n      container.invalidate(myGlobalRankProvider);\n"
  "      container.invalidate(leagueLeaderboardProvider);\n      container.invalidate(leaguePicksProvider);\n"),
 ("e.code == '23505'", "e.code == DbError.uniqueViolation"),
 ("  /// Solo en modo debug: copia el token de sesion para las pruebas de seguridad.\n",
  """  /// Borra los datos del usuario y su cuenta (funcion delete_my_account en SQL).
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
"""),
 ("                    label: const Text('Cerrar sesión'),\n                  ),\n",
  "                    label: const Text('Cerrar sesión'),\n                  ),\n"
  "                  if (!isAdmin) ...[\n                    const SizedBox(height: 8),\n"
  "                    TextButton.icon(\n                      onPressed: _deleteAccount,\n"
  "                      icon: const Icon(Icons.delete_forever_outlined),\n"
  "                      label: const Text('Eliminar mi cuenta'),\n                    ),\n                  ],\n"))

# ------------------------------------------------------------ login, main, router
edit(L + 'features/auth/login_page.dart',
 ("import '../../core/widgets/legal_notice.dart';\n",
  "import '../../core/config/app_config.dart';\nimport '../../core/widgets/legal_notice.dart';\n"),
 ("Text('Winter 2027', style: theme.textTheme.titleMedium),",
  "Text(kSeasonLabel, style: theme.textTheme.titleMedium),"))

edit(L + 'main.dart',
 ("import 'package:flutter/material.dart';\n",
  "import 'dart:ui' show PlatformDispatcher;\n\nimport 'package:flutter/material.dart';\n"),
 ("import 'package:flutter_riverpod/flutter_riverpod.dart';\n",
  "import 'package:flutter_localizations/flutter_localizations.dart';\nimport 'package:flutter_riverpod/flutter_riverpod.dart';\n"),
 ("  WidgetsFlutterBinding.ensureInitialized();\n",
  "  WidgetsFlutterBinding.ensureInitialized();\n"
  "  // Errores no capturados: aqui se enchufaria Sentry/Crashlytics si algun dia\n"
  "  // se usa. Por ahora al menos quedan en el log y no tumban la app.\n"
  "  FlutterError.onError = (details) {\n    FlutterError.presentError(details);\n"
  "    debugPrint('FlutterError: ${details.exceptionAsString()}');\n  };\n"
  "  PlatformDispatcher.instance.onError = (error, stack) {\n"
  "    debugPrint('Unhandled error: $error\\n$stack');\n    return true;\n  };\n"),
 ("      themeMode: ThemeMode.dark,\n",
  "      themeMode: ThemeMode.dark,\n      locale: const Locale('es'),\n"
  "      supportedLocales: const [Locale('es'), Locale('en')],\n"
  "      localizationsDelegates: GlobalMaterialLocalizations.delegates,\n"))

edit(L + 'core/router/app_router.dart',
 ("""  Future<void> _ensureProfile(SupabaseClient client, String uid) async {
    try {
      await client.rpc('ensure_profile');
    } on PostgrestException catch (error) {
      if (_ensuredFor == uid) _ensuredFor = null;
      debugPrint('Could not ensure profile (${error.code}): ${error.message}');
    }
  }
""",
  """  Future<void> _ensureProfile(SupabaseClient client, String uid) async {
    // Cualquier fallo (tambien de red, no solo PostgrestException) se
    // reintenta unas veces; si se agotan, se libera `_ensuredFor` para que el
    // proximo evento de sesion lo vuelva a intentar.
    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        await client.rpc('ensure_profile');
        return;
      } catch (error) {
        debugPrint('Could not ensure profile (attempt $attempt): $error');
        if (attempt < 3) {
          await Future<void>.delayed(Duration(seconds: 2 * attempt));
        }
      }
    }
    if (_ensuredFor == uid) _ensuredFor = null;
  }
"""))

edit('sql/01b_seed.sql',
 ("begin;\n\n-- Fnatic\n",
  "begin;\n\n-- Proteccion: este seed no es idempotente; ejecutarlo dos veces duplicaria\n"
  "-- equipos y jugadores y rompe los subselects. Si ya hay datos, se aborta.\n"
  "do $$ begin\n  if exists (select 1 from public.teams) then\n"
  "    raise exception 'El seed ya esta aplicado (public.teams no esta vacia)';\n"
  "  end if;\nend $$;\n\n-- Fnatic\n"))

GITIGNORE_LINES = [
    '# Claves de Supabase y configuracion local (--dart-define-from-file)',
    '/app/env*.json', '/app/.env*', '/app/dart_defines*.json', '/app/secrets*.json',
]
DELETE = [L + 'core/shell/placeholder_page.dart'] + [
    L + f'features/{d}/.gitkeep' for d in
    ('admin', 'auth', 'leagues', 'predictions', 'preseason', 'ranking', 'schedule', 'teams')]

# ---------------------------------------------------------------- motor
def read(p):
    raw = p.read_bytes()
    crlf = b'\r\n' in raw
    text = raw.decode('utf-8')
    return (text.replace('\r\n', '\n') if crlf else text), crlf

def apply(text, pairs):
    problems, applied, skipped = [], 0, 0
    for old, new in pairs:
        if new and new in text:                 # ya aplicado
            skipped += 1; continue
        n = text.count(old)
        if n == 1:
            text = text.replace(old, new, 1); applied += 1
        elif n == 0 and new == '':
            skipped += 1                        # borrado ya hecho
        else:
            problems.append((old, n))
    return text, problems, applied, skipped


def adapt_to_pubspec():
    """Ajusta lo que depende de tu pubspec: nombre del paquete y localizaciones."""
    import re
    ps = ROOT / 'app/pubspec.yaml'
    if not ps.exists():
        print('(aviso: no encuentro app/pubspec.yaml; revisa a mano el nombre del paquete en app/test/*.dart '
              'y anade flutter_localizations)'); return
    text, crlf = read(ps)
    m = re.search(r'^name:\s*(\S+)', text, re.M)
    name = m.group(1) if m else None
    if name and name != 'quiniela_lec':
        for tf in (ROOT / 'app/test').glob('*_test.dart'):
            t, c = read(tf)
            if 'package:quiniela_lec/' in t:
                print(f'{"[dry-run] " if DRY else ""}{tf}: paquete -> {name}')
                if not DRY: tf.write_bytes(t.replace('package:quiniela_lec/', f'package:{name}/').encode())
    if 'flutter_localizations' not in text:
        anchor = 'dependencies:\n  flutter:\n    sdk: flutter\n'
        if anchor in text:
            print(f'{"[dry-run] " if DRY else ""}pubspec.yaml: + flutter_localizations')
            if not DRY:
                new = text.replace(anchor, anchor + '  flutter_localizations:\n    sdk: flutter\n', 1)
                ps.write_bytes((new.replace('\n', '\r\n') if crlf else new).encode())
        else:
            print('(aviso: anade a mano en app/pubspec.yaml, bajo dependencies:\n'
                  '   flutter_localizations:\n     sdk: flutter )')

def main():
    results, errors = {}, []
    for rel, pairs in EDITS.items():
        p = ROOT / rel
        if not p.exists():
            errors.append(f'{rel}: no existe'); continue
        text, crlf = read(p)
        new_text, problems, a, s = apply(text, pairs)
        for old, n in problems:
            first = old.strip().splitlines()[0][:70]
            errors.append(f'{rel}: ancla {"no encontrada" if n == 0 else f"repetida {n} veces"}: «{first}»')
        results[rel] = (new_text, crlf, a, s)
    if errors:
        print('NO SE HA MODIFICADO NADA. Problemas:\n  - ' + '\n  - '.join(errors))
        print('\nSi un fichero difiere de la version 1.0 que revise, aplica a mano ese cambio.')
        sys.exit(1)

    dart = shutil.which('dart')
    if dart:
        with tempfile.TemporaryDirectory() as td:
            files = []
            for rel, (t, _, a, _) in results.items():
                if rel.endswith('.dart') and a:
                    f = pathlib.Path(td) / rel.replace('/', '__'); f.write_text(t); files.append(f)
            if files:
                r = subprocess.run([dart, 'format', '--output=none', *map(str, files)],
                                   capture_output=True, text=True)
                if r.returncode != 0:
                    print('El resultado no se puede analizar (dart format):\n', r.stdout, r.stderr)
                    print('NO SE HA MODIFICADO NADA.'); sys.exit(2)
    else:
        print('(aviso: `dart` no esta en el PATH; no se comprueba la sintaxis)')

    for rel, (t, crlf, a, s) in results.items():
        print(f'{"[dry-run] " if DRY else ""}{rel}: {a} cambios aplicados, {s} ya estaban')
        if not DRY and a:
            (ROOT / rel).write_bytes((t.replace('\n', '\r\n') if crlf else t).encode('utf-8'))
    for rel in DELETE:
        p = ROOT / rel
        if p.exists():
            print(f'{"[dry-run] " if DRY else ""}borrar {rel}')
            if not DRY: p.unlink()
    adapt_to_pubspec()
    gi = ROOT / '.gitignore'
    if gi.exists():
        cur = gi.read_text()
        missing = [l for l in GITIGNORE_LINES if l not in cur.splitlines()]
        if missing:
            print(f'{"[dry-run] " if DRY else ""}.gitignore: +{len(missing)} lineas')
            if not DRY: gi.write_text(cur.rstrip('\n') + '\n\n' + '\n'.join(missing) + '\n')
    print('\nHecho.' if not DRY else '\nSimulacion terminada: todo coincide.')

main()
