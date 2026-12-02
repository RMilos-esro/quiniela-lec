/// Valores que cambian de un split a otro, en un unico sitio.

/// Texto de la pantalla de login (aun no hay sesion, asi que no se puede leer
/// el nombre del split de la base de datos). Se puede cambiar al compilar con
/// --dart-define=SEASON_LABEL="Spring 2027".
const String kSeasonLabel = String.fromEnvironment(
  'SEASON_LABEL',
  defaultValue: 'Winter 2027',
);

/// Equipos que llegan a playoffs. Debe coincidir con la restriccion de
/// preseason_picks y con admin_score_preseason en SQL (04 y 13).
const int kPlayoffSlots = 6;
