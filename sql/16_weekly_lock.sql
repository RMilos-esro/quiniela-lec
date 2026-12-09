-- Cierre semanal: en liga regular, una jornada (round_label) se cierra cuando
-- empieza su primera serie. Playoffs: cada serie cierra a su hora.
-- shortcut: agrupa por round_label (el texto debe ser identico), pasar a una
-- columna numerica si algun dia hay jornadas con etiquetas distintas.
begin;

create or replace function public.series_lock_at(p_series uuid) returns timestamptz
language sql stable set search_path = '' as $$
  select case
    when s.stage = 'regular' and s.round_label is not null then (
      select min(o.scheduled_at) from public.series o
      where o.split_id = s.split_id and o.stage = 'regular'
        and o.round_label = s.round_label)
    else s.scheduled_at end
  from public.series s where s.id = p_series
$$;
revoke execute on function public.series_lock_at(uuid) from public, anon;
grant execute on function public.series_lock_at(uuid) to authenticated;

create or replace function public.validate_prediction() returns trigger
language plpgsql set search_path = '' as $$
declare s public.series%rowtype;
begin
  select * into s from public.series where id = new.series_id;
  if not found then raise exception 'serie no encontrada'; end if;
  if s.team_a_id is null or s.team_b_id is null then
    raise exception 'serie sin equipos definidos';
  end if;
  if now() >= public.series_lock_at(s.id) or s.status <> 'scheduled' then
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

-- Las predicciones de los companeros se revelan al cierre, no al inicio de cada serie.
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
    and public.series_lock_at(s.id) <= now()
    and public.is_league_member(p_league) $$;

commit;