-- Fase 5: calendario (series), clasificacion y funciones de administracion.
begin;

create table if not exists public.series (
  id uuid primary key default gen_random_uuid(),
  split_id uuid not null references public.splits,
  stage text not null check (stage in ('regular','playoffs')),
  round_label text,                         -- 'Semana 1', 'Playoffs · Ronda 1'
  best_of smallint not null check (best_of in (3,5)),
  team_a_id uuid references public.teams,   -- null hasta que se conozca el cruce
  team_b_id uuid references public.teams,
  scheduled_at timestamptz not null,        -- siempre en UTC
  status text not null default 'scheduled'
    check (status in ('scheduled','live','finished')),
  score_a smallint,
  score_b smallint,
  winner_id uuid references public.teams,
  check (team_a_id is null or team_b_id is null or team_a_id <> team_b_id),
  unique (split_id, team_a_id, team_b_id, scheduled_at)
);
create index if not exists series_split_time_idx
  on public.series (split_id, scheduled_at);

alter table public.series enable row level security;
drop policy if exists "read series" on public.series;
create policy "read series" on public.series
  for select to authenticated using (true);
grant select on table public.series to authenticated;

-- Clasificacion de liga regular. Desempate simplificado (victorias de serie y
-- diferencia de partidas); puede no coincidir con el desempate oficial de Riot.
create or replace view public.standings as
with res as (
  select split_id, team_a_id as team_id,
         (score_a > score_b)::int as w, (score_a < score_b)::int as l,
         score_a as gw, score_b as gl
  from public.series
  where stage = 'regular' and status = 'finished'
  union all
  select split_id, team_b_id,
         (score_b > score_a)::int, (score_b < score_a)::int,
         score_b, score_a
  from public.series
  where stage = 'regular' and status = 'finished'
)
select split_id, team_id,
       sum(w) as series_w, sum(l) as series_l,
       sum(gw) as games_w, sum(gl) as games_l,
       sum(gw) - sum(gl) as game_diff
from res
group by split_id, team_id;
grant select on public.standings to authenticated;

-- ---------- Funciones de administracion (solo is_admin) ----------

create or replace function public.admin_set_result(
  p_series uuid, p_score_a int, p_score_b int
) returns void
language plpgsql security definer set search_path = public as $$
declare s series%rowtype; need int;
begin
  if not exists (select 1 from profiles where id = auth.uid() and is_admin) then
    raise exception 'no autorizado';
  end if;
  select * into s from series where id = p_series;
  if not found then raise exception 'serie no encontrada'; end if;
  if s.team_a_id is null or s.team_b_id is null then
    raise exception 'la serie no tiene los dos equipos definidos';
  end if;
  need := s.best_of / 2 + 1;                 -- 2 en Bo3, 3 en Bo5
  if greatest(p_score_a, p_score_b) <> need or least(p_score_a, p_score_b) >= need then
    raise exception 'marcador invalido';
  end if;
  update series set
    score_a = p_score_a, score_b = p_score_b,
    winner_id = case when p_score_a > p_score_b then team_a_id else team_b_id end,
    status = 'finished'
  where id = p_series;
  -- perform score_series(p_series);        -- se activa en la Fase 6
end $$;

create or replace function public.admin_clear_result(p_series uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from profiles where id = auth.uid() and is_admin) then
    raise exception 'no autorizado';
  end if;
  update series set score_a = null, score_b = null, winner_id = null,
                    status = 'scheduled'
  where id = p_series;
  -- Fase 6: aqui tambien se borraran los puntos de esa serie.
end $$;

create or replace function public.admin_update_series(
  p_series uuid, p_scheduled_at timestamptz, p_team_a uuid, p_team_b uuid
) returns void
language plpgsql security definer set search_path = public as $$
declare s series%rowtype;
begin
  if not exists (select 1 from profiles where id = auth.uid() and is_admin) then
    raise exception 'no autorizado';
  end if;
  select * into s from series where id = p_series;
  if not found then raise exception 'serie no encontrada'; end if;
  if s.status = 'finished'
     and (p_team_a is distinct from s.team_a_id or p_team_b is distinct from s.team_b_id) then
    raise exception 'borra el resultado antes de cambiar los equipos';
  end if;
  if p_team_a is not null and p_team_a = p_team_b then
    raise exception 'equipos repetidos';
  end if;
  update series set
    scheduled_at = coalesce(p_scheduled_at, scheduled_at),
    team_a_id = p_team_a,
    team_b_id = p_team_b
  where id = p_series;
end $$;

revoke execute on function public.admin_set_result(uuid, int, int) from public, anon;
revoke execute on function public.admin_clear_result(uuid) from public, anon;
revoke execute on function public.admin_update_series(uuid, timestamptz, uuid, uuid) from public, anon;
grant execute on function public.admin_set_result(uuid, int, int) to authenticated;
grant execute on function public.admin_clear_result(uuid) to authenticated;
grant execute on function public.admin_update_series(uuid, timestamptz, uuid, uuid) to authenticated;

commit;
