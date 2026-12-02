-- Fase 8b: funciones reescritas. Idempotente. Ejecutar despues de 12.
--
--  * search_path = '' en todas (nombres siempre cualificados con public.).
--  * Codigos de error propios (SQLSTATE LQxxx) para que la app no dependa del
--    texto del mensaje. El texto se mantiene igual por compatibilidad.
--  * Validaciones de servidor que antes solo hacia la interfaz.
--  * Codigos de invitacion de 10 caracteres, limites y freno a la fuerza bruta.
--
--  LQ001 predicciones cerradas      LQ004 demasiados intentos de union
--  LQ002 pretemporada cerrada       LQ005 limite alcanzado (ligas/miembros)
begin;

-- ------------------------------------------------------------- utilidades
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = auth.uid() and is_admin)
$$;

create or replace function public.is_league_member(p_league uuid) returns boolean
language sql security definer stable set search_path = '' as $$
  select exists (select 1 from public.league_members
                 where league_id = p_league and user_id = auth.uid())
$$;

-- --------------------------------------------------------------- triggers
create or replace function public.validate_prediction() returns trigger
language plpgsql set search_path = '' as $$
declare s public.series%rowtype;
begin
  select * into s from public.series where id = new.series_id;
  if not found then raise exception 'serie no encontrada'; end if;
  if s.team_a_id is null or s.team_b_id is null then
    raise exception 'serie sin equipos definidos';
  end if;
  if now() >= s.scheduled_at or s.status <> 'scheduled' then
    raise exception 'predicciones cerradas' using errcode = 'LQ001';
  end if;
  if new.predicted_winner_id not in (s.team_a_id, s.team_b_id) then
    raise exception 'ganador invalido';
  end if;
  if new.predicted_loser_wins < 0 or new.predicted_loser_wins >= s.best_of / 2 + 1 then
    raise exception 'marcador invalido';
  end if;
  new.updated_at := now();
  return new;
end $$;

create or replace function public.lock_preseason() returns trigger
language plpgsql set search_path = '' as $$
begin
  if now() >= (select starts_at from public.splits where id = new.split_id) then
    raise exception 'pretemporada cerrada' using errcode = 'LQ002';
  end if;
  if (select count(distinct u.team) from unnest(new.playoff_team_ids) as u(team)) <> 6 then
    raise exception 'equipos repetidos';
  end if;
  if (select count(*) from public.teams t where t.id = any(new.playoff_team_ids)) <> 6 then
    raise exception 'equipo desconocido';
  end if;
  new.updated_at := now();
  return new;
end $$;

-- ------------------------------------------------------------ puntuacion
create or replace function public.score_series(p_series uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare s public.series%rowtype; r public.scoring_rules%rowtype;
begin
  select * into s from public.series where id = p_series and status = 'finished';
  if not found then return; end if;
  select * into r from public.scoring_rules where stage = s.stage;

  delete from public.point_events
  where ref_key in ('series:' || p_series::text || ':winner',
                    'series:' || p_series::text || ':score');

  insert into public.point_events (user_id, split_id, ref_key, reason, points)
    select p.user_id, s.split_id, 'series:' || p_series::text || ':winner',
           'winner', r.winner_points
    from public.predictions p
    where p.series_id = p_series and p.predicted_winner_id = s.winner_id;

  insert into public.point_events (user_id, split_id, ref_key, reason, points)
    select p.user_id, s.split_id, 'series:' || p_series::text || ':score',
           'exact_score', r.exact_score_points
    from public.predictions p
    where p.series_id = p_series
      and p.predicted_winner_id = s.winner_id
      and p.predicted_loser_wins = least(s.score_a, s.score_b);
end $$;

-- ----------------------------------------------------------------- admin
create or replace function public.admin_set_result(
  p_series uuid, p_score_a int, p_score_b int
) returns void
language plpgsql security definer set search_path = '' as $$
declare s public.series%rowtype; need int;
begin
  if not public.is_admin() then
    raise exception 'no autorizado' using errcode = '42501';
  end if;
  select * into s from public.series where id = p_series;
  if not found then raise exception 'serie no encontrada'; end if;
  if s.team_a_id is null or s.team_b_id is null then
    raise exception 'la serie no tiene los dos equipos definidos';
  end if;
  need := s.best_of / 2 + 1;                 -- 2 en Bo3, 3 en Bo5
  if greatest(p_score_a, p_score_b) <> need or least(p_score_a, p_score_b) >= need
     or least(p_score_a, p_score_b) < 0 then
    raise exception 'marcador invalido';
  end if;
  update public.series set
    score_a = p_score_a, score_b = p_score_b,
    winner_id = case when p_score_a > p_score_b then team_a_id else team_b_id end,
    status = 'finished'
  where id = p_series;
  perform public.score_series(p_series);
end $$;

create or replace function public.admin_clear_result(p_series uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then
    raise exception 'no autorizado' using errcode = '42501';
  end if;
  update public.series set score_a = null, score_b = null, winner_id = null,
                           status = 'scheduled'
  where id = p_series;
  delete from public.point_events
  where ref_key in ('series:' || p_series::text || ':winner',
                    'series:' || p_series::text || ':score');
end $$;

create or replace function public.admin_update_series(
  p_series uuid, p_scheduled_at timestamptz, p_team_a uuid, p_team_b uuid
) returns void
language plpgsql security definer set search_path = '' as $$
declare s public.series%rowtype;
begin
  if not public.is_admin() then
    raise exception 'no autorizado' using errcode = '42501';
  end if;
  select * into s from public.series where id = p_series;
  if not found then raise exception 'serie no encontrada'; end if;

  -- Una serie que ya empezo tiene los pronosticos revelados a las ligas:
  -- no se puede mover (reabriria las predicciones).
  if s.scheduled_at <= now()
     and p_scheduled_at is not null
     and p_scheduled_at <> s.scheduled_at then
    raise exception 'la serie ya ha empezado: no se puede cambiar la fecha';
  end if;

  if (p_team_a is distinct from s.team_a_id or p_team_b is distinct from s.team_b_id) then
    if s.status = 'finished' then
      raise exception 'borra el resultado antes de cambiar los equipos';
    end if;
    if exists (select 1 from public.predictions where series_id = p_series) then
      raise exception 'ya hay predicciones: no se pueden cambiar los equipos';
    end if;
  end if;
  if p_team_a is not null and p_team_a = p_team_b then
    raise exception 'equipos repetidos';
  end if;
  update public.series set
    scheduled_at = coalesce(p_scheduled_at, scheduled_at),
    team_a_id = p_team_a,
    team_b_id = p_team_b
  where id = p_series;
end $$;

create or replace function public.admin_score_preseason(
  p_split uuid, p_champion uuid, p_playoffs uuid[]
) returns void
language plpgsql security definer set search_path = '' as $$
declare v_start timestamptz;
begin
  if not public.is_admin() then
    raise exception 'no autorizado' using errcode = '42501';
  end if;
  select starts_at into v_start from public.splits where id = p_split;
  if not found then raise exception 'split no encontrado'; end if;
  if now() < v_start then
    raise exception 'la pretemporada sigue abierta: no se puede puntuar todavia';
  end if;
  if p_playoffs is null
     or (select count(distinct t) from unnest(p_playoffs) as t) <> 6 then
    raise exception 'se esperan 6 equipos distintos';
  end if;
  if (select count(*) from public.teams where id = any(p_playoffs)) <> 6 then
    raise exception 'equipo desconocido';
  end if;
  if p_champion is null or not (p_champion = any(p_playoffs)) then
    raise exception 'el campeon debe estar entre los 6 equipos';
  end if;

  delete from public.point_events where split_id = p_split and ref_key like 'pre:%';
  insert into public.point_events (user_id, split_id, ref_key, reason, points)
    select user_id, p_split, 'pre:champion', 'champion', 10
    from public.preseason_picks
    where split_id = p_split and champion_team_id = p_champion;
  insert into public.point_events (user_id, split_id, ref_key, reason, points)
    select pp.user_id, p_split, 'pre:playoff:' || u.team, 'playoff_team', 2
    from public.preseason_picks pp,
         unnest(array(select distinct unnest(pp.playoff_team_ids))) as u(team)
    where pp.split_id = p_split and u.team = any(p_playoffs);
end $$;

-- ----------------------------------------------------------------- ligas
-- Limites (ajustables): 10 ligas propias, 30 ligas por usuario, 100 miembros.
alter table public.leagues alter column invite_code
  set default upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));

create or replace function public.create_league(p_name text, p_description text default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare l uuid; tries int := 0;
begin
  if auth.uid() is null then
    raise exception 'no autenticado' using errcode = '28000';
  end if;
  if char_length(trim(coalesce(p_name, ''))) not between 3 and 40 then
    raise exception 'el nombre debe tener entre 3 y 40 caracteres';
  end if;
  if (select count(*) from public.leagues where owner_id = auth.uid()) >= 10 then
    raise exception 'has alcanzado el maximo de 10 ligas propias' using errcode = 'LQ005';
  end if;
  loop
    begin
      insert into public.leagues (name, description, owner_id)
        values (trim(p_name), nullif(trim(coalesce(p_description, '')), ''), auth.uid())
        returning id into l;
      exit;
    exception when unique_violation then      -- codigo de invitacion repetido
      tries := tries + 1;
      if tries >= 5 then raise; end if;
    end;
  end loop;
  insert into public.league_members (league_id, user_id, role)
    values (l, auth.uid(), 'owner');
  return l;
end $$;

-- Devuelve NULL si el codigo no existe (una excepcion revertiria el registro
-- del intento fallido y el freno no funcionaria).
create or replace function public.join_league(p_code text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare l uuid; uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'no autenticado' using errcode = '28000';
  end if;
  if (select count(*) from public.join_failures
      where user_id = uid and created_at > now() - interval '15 minutes') >= 10 then
    raise exception 'demasiados intentos: espera unos minutos' using errcode = 'LQ004';
  end if;

  select id into l from public.leagues
   where invite_code = upper(trim(coalesce(p_code, '')));
  if l is null then
    insert into public.join_failures (user_id) values (uid);
    delete from public.join_failures where created_at < now() - interval '1 day';
    return null;
  end if;

  if exists (select 1 from public.league_members where league_id = l and user_id = uid) then
    return l;                                  -- ya eres miembro
  end if;
  if (select count(*) from public.league_members where league_id = l) >= 100 then
    raise exception 'la liga esta llena' using errcode = 'LQ005';
  end if;
  if (select count(*) from public.league_members where user_id = uid) >= 30 then
    raise exception 'has alcanzado el maximo de 30 ligas' using errcode = 'LQ005';
  end if;
  insert into public.league_members (league_id, user_id) values (l, uid)
    on conflict do nothing;
  return l;
end $$;

create or replace function public.leave_league(p_league uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare r text;
begin
  select role into r from public.league_members
   where league_id = p_league and user_id = auth.uid();
  if r is null then raise exception 'no perteneces a esta liga'; end if;
  if r = 'owner' then raise exception 'el propietario no puede salir: elimina la liga'; end if;
  delete from public.league_members where league_id = p_league and user_id = auth.uid();
end $$;

create or replace function public.delete_league(p_league uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.leagues where id = p_league and owner_id = auth.uid()) then
    raise exception 'solo el propietario puede eliminar la liga';
  end if;
  delete from public.leagues where id = p_league;   -- los miembros se borran en cascada
end $$;

-- -------------------------------------------------------------- rankings
create or replace function public.league_leaderboard(p_league uuid, p_split uuid)
returns table (rank bigint, user_id uuid, username text, points bigint, hits bigint, exacts bigint)
language sql security definer stable set search_path = '' as $$
  with t as (
    select m.user_id, p.username,
           coalesce(sum(e.points), 0)::bigint as points,
           (count(*) filter (where e.reason = 'winner'))::bigint as hits,
           (count(*) filter (where e.reason = 'exact_score'))::bigint as exacts
    from public.league_members m
    join public.profiles p on p.id = m.user_id
    left join public.point_events e on e.user_id = m.user_id and e.split_id = p_split
    where m.league_id = p_league and public.is_league_member(p_league)
    group by m.user_id, p.username)
  select rank() over (order by points desc, hits desc), user_id, username, points, hits, exacts
  from t order by 1, username $$;

create or replace function public.global_leaderboard(p_split uuid)
returns table (rank bigint, user_id uuid, username text, points bigint, hits bigint, exacts bigint)
language sql security definer stable set search_path = '' as $$
  with t as (
    select p.id as user_id, p.username,
           coalesce(sum(e.points), 0)::bigint as points,
           (count(*) filter (where e.reason = 'winner'))::bigint as hits,
           (count(*) filter (where e.reason = 'exact_score'))::bigint as exacts
    from public.profiles p
    left join public.point_events e on e.user_id = p.id and e.split_id = p_split
    group by p.id, p.username)
  select rank() over (order by points desc, hits desc), user_id, username, points, hits, exacts
  from t order by 1, username limit 200 $$;

-- Mi posicion real y el total de jugadores (el top 200 no basta para esto).
create or replace function public.my_global_rank(p_split uuid)
returns table (rank bigint, points bigint, total bigint)
language sql security definer stable set search_path = '' as $$
  with t as (
    select p.id as user_id,
           coalesce(sum(e.points), 0)::bigint as points,
           (count(*) filter (where e.reason = 'winner'))::bigint as hits
    from public.profiles p
    left join public.point_events e on e.user_id = p.id and e.split_id = p_split
    group by p.id),
  r as (
    select user_id, points,
           rank() over (order by points desc, hits desc) as rank,
           count(*) over () as total
    from t)
  select r.rank, r.points, r.total from r where r.user_id = auth.uid() $$;

-- Predicciones de los companeros: solo series ya empezadas y solo miembros.
create or replace function public.league_picks(p_league uuid, p_split uuid)
returns table (user_id uuid, username text, series_id uuid,
               predicted_winner_id uuid, predicted_loser_wins int)
language sql security definer stable set search_path = '' as $$
  select pr.user_id, p.username, pr.series_id, pr.predicted_winner_id,
         pr.predicted_loser_wins::int
  from public.predictions pr
  join public.series s on s.id = pr.series_id
  join public.league_members m on m.user_id = pr.user_id and m.league_id = p_league
  join public.profiles p on p.id = pr.user_id
  where s.split_id = p_split
    and s.scheduled_at <= now()
    and public.is_league_member(p_league) $$;

-- Solo despues del cierre de la pretemporada.
create or replace function public.league_preseason_picks(p_league uuid, p_split uuid)
returns table (user_id uuid, username text, champion_team_id uuid, playoff_team_ids uuid[])
language sql security definer stable set search_path = '' as $$
  select pp.user_id, p.username, pp.champion_team_id, pp.playoff_team_ids
  from public.preseason_picks pp
  join public.league_members m on m.user_id = pp.user_id and m.league_id = p_league
  join public.profiles p on p.id = pp.user_id
  where pp.split_id = p_split
    and now() >= (select starts_at from public.splits where id = p_split)
    and public.is_league_member(p_league) $$;

-- ---------------------------------------------------------------- permisos
-- Internas: nadie las llama desde la API.
revoke execute on function public.score_series(uuid) from public, anon, authenticated;
revoke execute on function public.validate_prediction() from public, anon, authenticated;
revoke execute on function public.lock_preseason() from public, anon, authenticated;

-- API: solo usuarios con sesion.
revoke execute on function public.is_admin() from public, anon;
revoke execute on function public.is_league_member(uuid) from public, anon;
revoke execute on function public.admin_set_result(uuid, int, int) from public, anon;
revoke execute on function public.admin_clear_result(uuid) from public, anon;
revoke execute on function public.admin_update_series(uuid, timestamptz, uuid, uuid) from public, anon;
revoke execute on function public.admin_score_preseason(uuid, uuid, uuid[]) from public, anon;
revoke execute on function public.create_league(text, text) from public, anon;
revoke execute on function public.join_league(text) from public, anon;
revoke execute on function public.leave_league(uuid) from public, anon;
revoke execute on function public.delete_league(uuid) from public, anon;
revoke execute on function public.league_leaderboard(uuid, uuid) from public, anon;
revoke execute on function public.global_leaderboard(uuid) from public, anon;
revoke execute on function public.my_global_rank(uuid) from public, anon;
revoke execute on function public.league_picks(uuid, uuid) from public, anon;
revoke execute on function public.league_preseason_picks(uuid, uuid) from public, anon;

grant execute on function public.is_admin() to authenticated;
grant execute on function public.is_league_member(uuid) to authenticated;
grant execute on function public.admin_set_result(uuid, int, int) to authenticated;
grant execute on function public.admin_clear_result(uuid) to authenticated;
grant execute on function public.admin_update_series(uuid, timestamptz, uuid, uuid) to authenticated;
grant execute on function public.admin_score_preseason(uuid, uuid, uuid[]) to authenticated;
grant execute on function public.create_league(text, text) to authenticated;
grant execute on function public.join_league(text) to authenticated;
grant execute on function public.leave_league(uuid) to authenticated;
grant execute on function public.delete_league(uuid) to authenticated;
grant execute on function public.league_leaderboard(uuid, uuid) to authenticated;
grant execute on function public.global_leaderboard(uuid) to authenticated;
grant execute on function public.my_global_rank(uuid) to authenticated;
grant execute on function public.league_picks(uuid, uuid) to authenticated;
grant execute on function public.league_preseason_picks(uuid, uuid) to authenticated;

commit;
