-- Fase 4: pretemporada (campeon + 6 equipos de playoffs) y tabla de puntos.
begin;

-- 0. Panel de admin: columna is_admin y que nadie pueda editarsela desde la app.
alter table public.profiles add column if not exists is_admin boolean not null default false;
revoke update on table public.profiles from authenticated;
grant update (username) on table public.profiles to authenticated;
grant select (is_admin) on table public.profiles to authenticated;

-- 1. Puntos (los escriben solo funciones del servidor)
create table if not exists public.point_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles,
  split_id uuid not null references public.splits,
  ref_key text not null,              -- 'pre:champion', 'series:<id>:winner'...
  reason text not null,
  points int not null,
  created_at timestamptz not null default now(),
  unique (user_id, ref_key)           -- impide duplicar puntos
);
alter table public.point_events enable row level security;
drop policy if exists "own points" on public.point_events;
create policy "own points" on public.point_events
  for select to authenticated using (user_id = auth.uid());
grant select on table public.point_events to authenticated;

-- 2. Elecciones de pretemporada
create table if not exists public.preseason_picks (
  user_id uuid not null references public.profiles,
  split_id uuid not null references public.splits,
  champion_team_id uuid not null references public.teams,
  playoff_team_ids uuid[] not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, split_id),
  check (cardinality(playoff_team_ids) = 6
         and champion_team_id = any(playoff_team_ids))
);
alter table public.preseason_picks enable row level security;
drop policy if exists "own picks" on public.preseason_picks;
create policy "own picks" on public.preseason_picks
  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update on table public.preseason_picks to authenticated;

-- Bloqueo en el servidor: aunque la app falle, no se puede guardar tras el cierre.
create or replace function public.lock_preseason() returns trigger
language plpgsql as $$
begin
  if now() >= (select starts_at from public.splits where id = new.split_id) then
    raise exception 'pretemporada cerrada';
  end if;
  if (select count(distinct u.team) from unnest(new.playoff_team_ids) as u(team)) <> 6 then
    raise exception 'equipos repetidos';
  end if;
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists preseason_lock on public.preseason_picks;
create trigger preseason_lock
  before insert or update on public.preseason_picks
  for each row execute function public.lock_preseason();

-- 3. Puntuacion de pretemporada: se ejecuta UNA vez al acabar el split (solo admin).
--    Se puede repetir sin duplicar puntos (borra y recalcula).
create or replace function public.admin_score_preseason(
  p_split uuid, p_champion uuid, p_playoffs uuid[]
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from profiles where id = auth.uid() and is_admin) then
    raise exception 'no autorizado';
  end if;
  delete from point_events where split_id = p_split and ref_key like 'pre:%';
  insert into point_events (user_id, split_id, ref_key, reason, points)
    select user_id, p_split, 'pre:champion', 'champion', 10
    from preseason_picks
    where split_id = p_split and champion_team_id = p_champion;
  insert into point_events (user_id, split_id, ref_key, reason, points)
    select pp.user_id, p_split, 'pre:playoff:' || u.team, 'playoff_team', 2
    from preseason_picks pp,
         unnest(array(select distinct unnest(pp.playoff_team_ids))) as u(team)
    where pp.split_id = p_split and u.team = any(p_playoffs);
end $$;
revoke execute on function public.admin_score_preseason(uuid, uuid, uuid[]) from public, anon;
grant execute on function public.admin_score_preseason(uuid, uuid, uuid[]) to authenticated;

commit;