# Quiniela LEC · v1.1

Todo lo del análisis, salvo lo que aparece en "No incluido". Léelo entero antes de aplicar: el **orden importa**.

## Orden de aplicación

1. **SQL, en este orden** (Supabase → SQL Editor, mejor primero en un proyecto de pruebas):
   `sql/12_security_hardening.sql` → `sql/13_functions_v2.sql` → `sql/14_split_and_profiles.sql`.
   Son idempotentes. La 12 **aborta** si `anon` conserva algún permiso, si `authenticated` puede borrar/vaciar algo o si falta RLS.
   Después ejecuta `sql/00_audit.sql` y comprueba que sale lo esperado.
   Para puntuar playoffs y campeón por separado, ejecuta también `sql/17_preseason_partial_scoring.sql` después de las migraciones existentes.
2. **Copia esta carpeta encima del repo** (`app/`, `sql/`, `tools/`, `.github/`).
3. Desde la raíz del repo: `python3 tools/apply_v1_1.py --dry-run` y, si todo coincide, `python3 tools/apply_v1_1.py`.
   Aplica los cambios a tus ficheros existentes. Es atómico: si un ancla no coincide no toca nada y dice cuál.
   Si tienes `dart` en el PATH comprueba además que cada fichero resultante se puede analizar.
4. `cd app && flutter pub get && flutter analyze && flutter test`.
5. Despliega la app **después** de las migraciones SQL, incluida la 17 para el nuevo flujo de puntuación de pretemporada.

`git diff` te enseñará exactamente qué ha cambiado.

## Qué se ha verificado y qué no

| | Estado |
|---|---|
| SQL 12–14 | **Ejecutado en Postgres 16**: 70 comprobaciones (permisos, cierres, puntuación, ligas, rankings, borrado de cuenta) y aplicado dos veces. Repetible con `tools/sql_check/behave.py`. |
| Clasificación (`standings.dart`) | **Ejecutada**: 15 tests y 3000 temporadas aleatorias (orden, determinismo, W = L). |
| Resto del Dart (widgets) | **No compilado**: aquí no hay Flutter. Solo la sintaxis de los ficheros nuevos. El aplicador lo comprueba en tu máquina con `dart format` antes de escribir. |
| Anclas del aplicador | Escritas a partir de tu código tal como lo pegaste, no ejecutadas contra tu repo. Si falla una, te dice cuál. |

El baseline de las pruebas SQL reconstruye 02–09 y **supone** `01a` (splits, teams, players, rosters, profiles). Si tu esquema real difiere, ajústalo.

## Qué cambia

**Código**: reintentos que sí reintentan (invalidan el split, del que depende todo) · `ProviderScope.containerOf` antes de cada `await` (ya no se usa `ref` con el widget desmontado) · borradores de predicción que sobreviven a cambio de pestaña y scroll · cierres y cuentas atrás que se actualizan solos (tick de 15 s) · `ensure_profile` con 3 reintentos y cualquier tipo de error · ranking con tu posición real y total · historial sin ❌ falsos mientras cargan los puntos · errores de pretemporada de liga visibles · proveedores de liga ligados a la sesión · `authUserIdProvider` sin fuga · paginación que no depende de `max_rows` · clasificación con desempate recursivo, fuerza de victoria contando cada serie, `*` solo si afecta a playoffs y sin resaltar a nadie antes de jugar · guardas anti doble toque · aviso en `onError` global · localización en español · constantes en `core/config/app_config.dart` · borrar cuenta desde el perfil · tests.

**SQL**: permisos en lista cerrada · sin `DELETE` en predicciones/pretemporada · vista `standings` eliminada · `search_path = ''` en todo · códigos de error `LQ001…LQ005` · invitaciones de 10 caracteres + 10 fallos/15 min · límites (10 ligas propias, 30 por usuario, 100 miembros) · `admin_score_preseason` valida seis equipos y permite puntuar playoffs o campeón por separado sin borrar la otra categoría · `admin_update_series` no mueve series ya empezadas · `lock_preseason` valida que los equipos existen · índices · `splits.is_current` · alias de perfil neutro (`user_xxxxxxxx`) · `delete_my_account`.

## Cambios de comportamiento que debes conocer

- **`join_league` devuelve `NULL`** (antes lanzaba error) cuando el código no existe: una excepción revertiría el registro del intento fallido y el freno no funcionaría. Un cliente antiguo mostraría una pantalla rara; el nuevo lo trata bien.
- **Split activo**: la migración marca como activo el más reciente. A partir de ahora, insertar otro split **no cambia nada** hasta `select admin_set_current_split('<uuid>')`.
- **Nombres de usuario**: los nuevos son `user_xxxxxxxx`. Los existentes no se tocan; en `14` hay un `update` **comentado** para sustituir los que coinciden con la parte local del correo. Revísalo antes de activarlo.
- **Borrar cuenta**: las ligas que posee pasan al miembro más antiguo (o se eliminan si está solo). Un administrador no puede borrarse desde la app.
- **Límites** de ligas/miembros: editables en `13_functions_v2.sql`.

## Pasos manuales

- `app/pubspec.yaml`: el aplicador añade `flutter_localizations` si encuentra el bloque `dependencies:` estándar; si no, añádelo. Conviene fijar además `environment: flutter: ">=3.35.0"` (por `RadioGroup`).
- `.gitignore`: se añaden patrones para ficheros de claves; si tu fichero de `--dart-define-from-file` tiene otro nombre, añádelo.
- Login: el texto "Winter 2027" sale de `kSeasonLabel`; cámbialo con `--dart-define=SEASON_LABEL="Spring 2027"`.
- Códigos de competición sin nombre (`DCGI`, `WSCI`, `AM`, `LES`): rellena `_competitionNames` en `player_stats_data.dart`. No he querido inventarlos.
- `01b_seed.sql` recibe una guarda que aborta si `teams` ya tiene datos. `10b_rooster_asset.sql` es redundante con `01b` y `11`: consérvalo solo como historial.
- `11_stats_data.sql` (lo genera `tools/generar_stats.py`, que no he visto): haz que el generador compare el recuento de jugadores casados con el esperado y falle si no coincide.

## No incluido (y por qué)

- **Quitar el global `supabase`**: es solo estilo y toca 4 ficheros sin ganancia funcional ahora. Lo dejo para cuando metas tests de widgets.
- **Iconos de campeones** (`zaahen→zaheen`, apóstrofos): necesito `ls app/assets/icon_champions` para renombrar sin romper nada.
- **Migraciones con Supabase CLI**: depende de cómo despliegas; la numeración 12–14 sigue tu convención.
- **Código muerto de esquema** (`leagues.is_private`, rol `admin` de liga, estado `live`): son decisiones de producto, no bugs. Sí se borran `placeholder_page.dart` y los `.gitkeep`.

## Corrección de mi análisis anterior

El **punto 3** (spinner tras `invalidate`) estaba sobredimensionado. Un `ref.invalidate` directo mantiene el valor anterior (*refresh*); solo hay spinner cuando se recalcula por un cambio en una dependencia (*reload*). No hacía falta `skipLoadingOnReload`, y de hecho **no conviene** ponerlo en pantallas con botón de reintentar: con un error previo ocultaría la rueda de carga. No he cambiado nada por ese punto. Lo que sí es cierto es que tras mi arreglo del punto 1 el reintento recarga en cascada y muestra spinner, que es el feedback deseable.
