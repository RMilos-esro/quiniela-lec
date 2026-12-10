-- Puntua campeon y playoffs por separado sin borrar la otra categoria.
begin;

update public.point_events
   set ref_key = 'pre:' || split_id::text || ':' || substr(ref_key, 5)
 where ref_key = 'pre:champion' or ref_key like 'pre:playoff:%';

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
  if p_champion is null and p_playoffs is null then
    raise exception 'se debe puntuar el campeon o los playoffs';
  end if;
  if p_playoffs is not null then
    if cardinality(p_playoffs) <> 6
       or (select count(distinct t) from unnest(p_playoffs) as t) <> 6 then
      raise exception 'se esperan 6 equipos distintos';
    end if;
    if (select count(*) from public.teams where id = any(p_playoffs)) <> 6 then
      raise exception 'equipo desconocido';
    end if;
  end if;
  if p_champion is not null then
    if not exists (select 1 from public.teams where id = p_champion) then
      raise exception 'campeon desconocido';
    end if;
    if p_playoffs is not null and not (p_champion = any(p_playoffs)) then
      raise exception 'el campeon debe estar entre los 6 equipos';
    end if;
  end if;

  delete from public.point_events
  where split_id = p_split
    and ((p_champion is not null and reason = 'champion')
      or (p_playoffs is not null and reason = 'playoff_team'));

  if p_champion is not null then
    insert into public.point_events (user_id, split_id, ref_key, reason, points)
      select user_id, p_split, 'pre:' || p_split::text || ':champion',
             'champion', 10
      from public.preseason_picks
      where split_id = p_split and champion_team_id = p_champion;
  end if;
  if p_playoffs is not null then
    insert into public.point_events (user_id, split_id, ref_key, reason, points)
      select pp.user_id, p_split,
             'pre:' || p_split::text || ':playoff:' || u.team,
             'playoff_team', 2
      from public.preseason_picks pp,
           unnest(array(select distinct unnest(pp.playoff_team_ids))) as u(team)
      where pp.split_id = p_split and u.team = any(p_playoffs);
  end if;
end $$;

revoke execute on function public.admin_score_preseason(uuid, uuid, uuid[]) from public, anon;
grant execute on function public.admin_score_preseason(uuid, uuid, uuid[]) to authenticated;

commit;
