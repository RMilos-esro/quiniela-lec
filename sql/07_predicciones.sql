-- Fase 6: predicciones por serie, bloqueo en el servidor y puntuacion.
begin;

-- Puntos por tipo de serie (se pueden cambiar sin tocar la app)
create table if not exists public.scoring_rules (
  stage text primary key,
  winner_points int not null,
  exact_score_points int not null
);
insert into public.scoring_rules values ('regular', 3, 2), ('playoffs', 3, 3)
  on conflict (stage) do nothing;
alter table public.scoring_rules enable row level security;
drop policy if exists "read rules" on public.scoring_rules;
create policy "read rules" on public.scoring_rules
  for select to authenticated using (true);
grant select on table public.scoring_rules to authenticated;

-- Una prediccion por usuario y serie; cuenta en todas sus ligas y en el ranking global.
create table if not exists public.predictions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles,
  series_id uuid not null references public.series,
  predicted_winner_id uuid not null references public.teams,
  predicted_loser_wins smallint not null,    -- partidas que gana el perdedor (0 o 1 en Bo3; 0, 1 o 2 en Bo5)
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, series_id)
);
alter table public.predictions enable row level security;
drop policy if exists "own predictions" on public.predictions;
create policy "own predictions" on public.predictions
  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update on table public.predictions to authenticated;

-- Validacion y bloqueo en el servidor: aunque la app falle, no se puede
-- predecir una serie ya empezada ni con datos imposibles.
create or replace function public.validate_prediction() returns trigger
language plpgsql as $$
declare s public.series%rowtype;
begin
  select * into s from public.series where id = new.series_id;
  if not found then raise exception 'serie no encontrada'; end if;
  if s.team_a_id is null or s.team_b_id is null then
    raise exception 'serie sin equipos definidos';
  end if;
  if now() >= s.scheduled_at or s.status <> 'scheduled' then
    raise exception 'predicciones cerradas';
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

drop trigger if exists prediction_check on public.predictions;
create trigger prediction_check
  before insert or update on public.predictions
  for each row execute function public.validate_prediction();

-- Puntuacion de una serie. Borra y recalcula: ejecutarla dos veces o corregir
-- un resultado NO duplica puntos. Solo la llaman las funciones de admin.
create or replace function public.score_series(p_series uuid) returns void
language plpgsql security definer set search_path = public as $$
declare s series%rowtype; r scoring_rules%rowtype;
begin
  select * into s from series where id = p_series and status = 'finished';
  if not found then return; end if;
  select * into r from scoring_rules where stage = s.stage;

  delete from point_events where ref_key like 'series:' || p_series::text || ':%';

  insert into point_events (user_id, split_id, ref_key, reason, points)
    select p.user_id, s.split_id, 'series:' || p_series::text || ':winner',
           'winner', r.winner_points
    from predictions p
    where p.series_id = p_series and p.predicted_winner_id = s.winner_id;

  insert into point_events (user_id, split_id, ref_key, reason, points)
    select p.user_id, s.split_id, 'series:' || p_series::text || ':score',
           'exact_score', r.exact_score_points
    from predictions p
    where p.series_id = p_series
      and p.predicted_winner_id = s.winner_id
      and p.predicted_loser_wins = least(s.score_a, s.score_b);
end $$;
revoke execute on function public.score_series(uuid) from public, anon, authenticated;

-- ---- Funciones de admin actualizadas (ahora puntuan / limpian puntos) ----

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
  need := s.best_of / 2 + 1;
  if greatest(p_score_a, p_score_b) <> need or least(p_score_a, p_score_b) >= need then
    raise exception 'marcador invalido';
  end if;
  update series set
    score_a = p_score_a, score_b = p_score_b,
    winner_id = case when p_score_a > p_score_b then team_a_id else team_b_id end,
    status = 'finished'
  where id = p_series;
  perform score_series(p_series);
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
  delete from point_events where ref_key like 'series:' || p_series::text || ':%';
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
  if (p_team_a is distinct from s.team_a_id or p_team_b is distinct from s.team_b_id) then
    if s.status = 'finished' then
      raise exception 'borra el resultado antes de cambiar los equipos';
    end if;
    if exists (select 1 from predictions where series_id = p_series) then
      raise exception 'ya hay predicciones: no se pueden cambiar los equipos';
    end if;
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

commit;
