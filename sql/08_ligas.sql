-- Fase 7: ligas, ranking y reveal de predicciones entre amigos.
begin;

-- Nombres de usuario: unicos sin distinguir mayusculas y con longitud razonable
-- (los rankings los muestran a todos). 'not valid' no revisa las filas ya existentes.
create unique index if not exists profiles_username_lower_idx
  on public.profiles (lower(username));
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'profiles_username_len') then
    alter table public.profiles add constraint profiles_username_len
      check (char_length(username) between 3 and 30) not valid;
  end if;
end $$;

-- ---------------------------------------------------------------- tablas
create table if not exists public.leagues (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  invite_code text unique not null default upper(substr(md5(random()::text), 1, 6)),
  owner_id uuid not null references public.profiles,
  is_private boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.league_members (
  league_id uuid not null references public.leagues on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  role text not null default 'member' check (role in ('owner','admin','member')),
  joined_at timestamptz not null default now(),
  primary key (league_id, user_id)
);

create or replace function public.is_league_member(p_league uuid) returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from league_members
                 where league_id = p_league and user_id = auth.uid()) $$;

alter table public.leagues enable row level security;
alter table public.league_members enable row level security;
drop policy if exists "see my leagues" on public.leagues;
create policy "see my leagues" on public.leagues
  for select to authenticated using (public.is_league_member(id));
drop policy if exists "see members of my leagues" on public.league_members;
create policy "see members of my leagues" on public.league_members
  for select to authenticated using (public.is_league_member(league_id));
-- Sin politicas de insert/update/delete: todo cambio pasa por las funciones de abajo.
grant select on table public.leagues, public.league_members to authenticated;

-- ---------------------------------------------------------- acciones de liga
create or replace function public.create_league(p_name text, p_description text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare l uuid;
begin
  if auth.uid() is null then raise exception 'no autenticado'; end if;
  if char_length(trim(p_name)) not between 3 and 40 then
    raise exception 'el nombre debe tener entre 3 y 40 caracteres';
  end if;
  insert into leagues (name, description, owner_id)
    values (trim(p_name), nullif(trim(coalesce(p_description, '')), ''), auth.uid())
    returning id into l;
  insert into league_members (league_id, user_id, role) values (l, auth.uid(), 'owner');
  return l;
end $$;

create or replace function public.join_league(p_code text) returns uuid
language plpgsql security definer set search_path = public as $$
declare l uuid;
begin
  if auth.uid() is null then raise exception 'no autenticado'; end if;
  select id into l from leagues where invite_code = upper(trim(p_code));
  if l is null then raise exception 'codigo no valido'; end if;
  insert into league_members (league_id, user_id) values (l, auth.uid())
    on conflict do nothing;
  return l;
end $$;

create or replace function public.leave_league(p_league uuid) returns void
language plpgsql security definer set search_path = public as $$
declare r text;
begin
  select role into r from league_members where league_id = p_league and user_id = auth.uid();
  if r is null then raise exception 'no perteneces a esta liga'; end if;
  if r = 'owner' then raise exception 'el propietario no puede salir: elimina la liga'; end if;
  delete from league_members where league_id = p_league and user_id = auth.uid();
end $$;

create or replace function public.delete_league(p_league uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from leagues where id = p_league and owner_id = auth.uid()) then
    raise exception 'solo el propietario puede eliminar la liga';
  end if;
  delete from leagues where id = p_league;   -- los miembros se borran en cascada
end $$;

-- --------------------------------------------------------------- rankings
create or replace function public.league_leaderboard(p_league uuid, p_split uuid)
returns table (rank bigint, user_id uuid, username text, points bigint, hits bigint, exacts bigint)
language sql security definer stable set search_path = public as $$
  with t as (
    select m.user_id, p.username,
           coalesce(sum(e.points), 0)::bigint as points,
           (count(*) filter (where e.reason = 'winner'))::bigint as hits,
           (count(*) filter (where e.reason = 'exact_score'))::bigint as exacts
    from league_members m
    join profiles p on p.id = m.user_id
    left join point_events e on e.user_id = m.user_id and e.split_id = p_split
    where m.league_id = p_league and is_league_member(p_league)
    group by m.user_id, p.username)
  select rank() over (order by points desc, hits desc), user_id, username, points, hits, exacts
  from t order by 1, username $$;

create or replace function public.global_leaderboard(p_split uuid)
returns table (rank bigint, user_id uuid, username text, points bigint, hits bigint, exacts bigint)
language sql security definer stable set search_path = public as $$
  with t as (
    select p.id as user_id, p.username,
           coalesce(sum(e.points), 0)::bigint as points,
           (count(*) filter (where e.reason = 'winner'))::bigint as hits,
           (count(*) filter (where e.reason = 'exact_score'))::bigint as exacts
    from profiles p
    left join point_events e on e.user_id = p.id and e.split_id = p_split
    group by p.id, p.username)
  select rank() over (order by points desc, hits desc), user_id, username, points, hits, exacts
  from t order by 1, username limit 200 $$;

-- ------------------------------------------- predicciones de los companeros
-- Solo series que ya han empezado y solo para miembros de la liga.
create or replace function public.league_picks(p_league uuid, p_split uuid)
returns table (user_id uuid, username text, series_id uuid,
               predicted_winner_id uuid, predicted_loser_wins int)
language sql security definer stable set search_path = public as $$
  select pr.user_id, p.username, pr.series_id, pr.predicted_winner_id,
         pr.predicted_loser_wins::int
  from predictions pr
  join series s on s.id = pr.series_id
  join league_members m on m.user_id = pr.user_id and m.league_id = p_league
  join profiles p on p.id = pr.user_id
  where s.split_id = p_split
    and s.scheduled_at <= now()
    and is_league_member(p_league) $$;

-- Solo despues del cierre de la pretemporada.
create or replace function public.league_preseason_picks(p_league uuid, p_split uuid)
returns table (user_id uuid, username text, champion_team_id uuid, playoff_team_ids uuid[])
language sql security definer stable set search_path = public as $$
  select pp.user_id, p.username, pp.champion_team_id, pp.playoff_team_ids
  from preseason_picks pp
  join league_members m on m.user_id = pp.user_id and m.league_id = p_league
  join profiles p on p.id = pp.user_id
  where pp.split_id = p_split
    and now() >= (select starts_at from splits where id = p_split)
    and is_league_member(p_league) $$;

-- ------------------------------------------------------------------ permisos
revoke execute on function public.is_league_member(uuid) from public, anon;
revoke execute on function public.create_league(text, text) from public, anon;
revoke execute on function public.join_league(text) from public, anon;
revoke execute on function public.leave_league(uuid) from public, anon;
revoke execute on function public.delete_league(uuid) from public, anon;
revoke execute on function public.league_leaderboard(uuid, uuid) from public, anon;
revoke execute on function public.global_leaderboard(uuid) from public, anon;
revoke execute on function public.league_picks(uuid, uuid) from public, anon;
revoke execute on function public.league_preseason_picks(uuid, uuid) from public, anon;
grant execute on function public.is_league_member(uuid) to authenticated;
grant execute on function public.create_league(text, text) to authenticated;
grant execute on function public.join_league(text) to authenticated;
grant execute on function public.leave_league(uuid) to authenticated;
grant execute on function public.delete_league(uuid) to authenticated;
grant execute on function public.league_leaderboard(uuid, uuid) to authenticated;
grant execute on function public.global_leaderboard(uuid) to authenticated;
grant execute on function public.league_picks(uuid, uuid) to authenticated;
grant execute on function public.league_preseason_picks(uuid, uuid) to authenticated;

commit;