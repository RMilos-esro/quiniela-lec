-- Fase 8a: endurecimiento de permisos. Idempotente. Ejecutar ANTES de 13 y 14.
--
-- Idea: en Supabase las tablas nuevas nacen con ALL para anon y authenticated
-- (default privileges). Los scripts anteriores concedian lo necesario pero no
-- retiraban el resto. Aqui se retira todo y se concede solo lo imprescindible.
-- Al final, comprobaciones que ABORTAN la migracion si algo queda abierto.
begin;

-- ------------------------------------------------------------ tabla nueva
-- Intentos fallidos de unirse a una liga (limita la fuerza bruta de codigos).
-- Sin politicas ni permisos: solo la toca join_league (security definer).
create table if not exists public.join_failures (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.join_failures enable row level security;

-- ------------------------------------------------------ anon: nada, nunca
revoke all on all tables    in schema public from anon;
revoke all on all sequences in schema public from anon;
revoke all on all functions in schema public from anon, public;
alter default privileges in schema public revoke all on tables    from anon;
alter default privileges in schema public revoke all on sequences from anon;
alter default privileges in schema public revoke all on functions from anon;
-- Las funciones nuevas ya no nacen ejecutables por PUBLIC: cada script concede
-- EXECUTE de forma explicita a quien corresponda.
alter default privileges revoke execute on functions from public;

-- ------------------------------------------ authenticated: lista cerrada
revoke all on table
  public.splits, public.teams, public.players, public.rosters,
  public.series, public.scoring_rules, public.point_events,
  public.predictions, public.preseason_picks,
  public.leagues, public.league_members,
  public.player_season_stats, public.player_champion_stats,
  public.join_failures
from authenticated;

grant select on table
  public.splits, public.teams, public.players, public.rosters,
  public.series, public.scoring_rules, public.point_events,
  public.leagues, public.league_members,
  public.player_season_stats, public.player_champion_stats
to authenticated;

-- Predicciones y pretemporada: se crean y se editan (hasta el cierre, lo
-- impone el trigger) pero NO se borran: asi nadie oculta un pronostico fallado
-- una vez revelado a su liga.
grant select, insert, update on table
  public.predictions, public.preseason_picks
to authenticated;

-- profiles: por columnas.
revoke all on table public.profiles from authenticated;
grant select (id, username, is_admin) on table public.profiles to authenticated;
grant update (username) on table public.profiles to authenticated;

-- ------------------------------------------------------ objetos sobrantes
-- La app calcula la clasificacion en Dart; esta vista no se usa y, al ser de
-- su propietario, se saltaba RLS.
drop view if exists public.standings;

-- --------------------------------------------------------------- indices
create index if not exists point_events_split_user_idx
  on public.point_events (split_id, user_id);
create index if not exists point_events_ref_key_idx
  on public.point_events (ref_key);
create index if not exists predictions_series_idx
  on public.predictions (series_id);
create index if not exists series_split_stage_idx
  on public.series (split_id, stage);
create index if not exists join_failures_user_idx
  on public.join_failures (user_id, created_at);

-- --------------------------------------------------------- comprobaciones
do $$
declare bad text;
begin
  -- anon no puede tocar nada del esquema public
  select string_agg(c.relname, ', ') into bad
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind in ('r','v','m','p')
    and has_table_privilege('anon', c.oid,
          'select,insert,update,delete,truncate,references,trigger');
  if bad is not null then
    raise exception 'anon aun tiene permisos sobre: %', bad;
  end if;

  -- authenticated no puede borrar ni vaciar ninguna tabla
  select string_agg(c.relname, ', ') into bad
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind in ('r','p')
    and has_table_privilege('authenticated', c.oid, 'delete,truncate');
  if bad is not null then
    raise exception 'authenticated puede borrar/vaciar: %', bad;
  end if;

  -- toda tabla tiene RLS
  select string_agg(c.relname, ', ') into bad
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind in ('r','p') and not c.relrowsecurity;
  if bad is not null then
    raise exception 'tablas sin RLS: %', bad;
  end if;

  if exists (select 1 from public.series where round_label ilike '%EJEMPLO%') then
    raise warning 'Hay series de EJEMPLO (06_calendario.sql) en la base de datos.';
  end if;
end $$;

commit;
