begin;

do $$
declare
  v_split_id uuid;
begin
  select id into strict v_split_id
  from splits
  where name = 'LEC Winter 2027';

  if (
    select count(*)
    from teams
    where short_name in ('VIT', 'GX', 'MKOI', 'KC', 'SHFT', 'NAVI', 'G2', 'TH', 'SK', 'FNC')
  ) <> 10 then
    raise exception 'Falta algún equipo del calendario en la tabla teams.';
  end if;

  delete from predictions
  where series_id in (
    select id
    from series
    where split_id = v_split_id
      and round_label like '%(EJEMPLO)%'
  );

  delete from series
  where split_id = v_split_id
    and round_label like '%(EJEMPLO)%';
end
$$;

with cal (scheduled_at, round_label, team_a, team_b) as (
  values
    ('2027-01-15 17:00:00+00'::timestamptz, 'Semana 1', 'VIT', 'GX'),
    ('2027-01-15 19:15:00+00', 'Semana 1', 'MKOI', 'KC'),
    ('2027-01-16 17:00:00+00', 'Semana 1', 'SHFT', 'NAVI'),
    ('2027-01-16 19:15:00+00', 'Semana 1', 'G2', 'TH'),
    ('2027-01-17 17:00:00+00', 'Semana 1', 'GX', 'SK'),
    ('2027-01-17 19:15:00+00', 'Semana 1', 'KC', 'FNC'),
    ('2027-01-18 17:00:00+00', 'Semana 1', 'TH', 'SHFT'),
    ('2027-01-18 19:15:00+00', 'Semana 1', 'FNC', 'MKOI'),
    ('2027-01-21 17:00:00+00', 'Semana 2', 'SHFT', 'SK'),
    ('2027-01-21 19:15:00+00', 'Semana 2', 'NAVI', 'GX'),
    ('2027-01-22 17:00:00+00', 'Semana 2', 'VIT', 'FNC'),
    ('2027-01-22 19:15:00+00', 'Semana 2', 'SK', 'KC'),
    ('2027-01-23 17:00:00+00', 'Semana 2', 'GX', 'G2'),
    ('2027-01-23 19:15:00+00', 'Semana 2', 'TH', 'MKOI'),
    ('2027-01-24 14:00:00+00', 'Semana 2', 'SK', 'NAVI'),
    ('2027-01-24 16:15:00+00', 'Semana 2', 'FNC', 'SHFT'),
    ('2027-01-24 18:30:00+00', 'Semana 2', 'MKOI', 'VIT'),
    ('2027-01-25 17:00:00+00', 'Semana 2', 'G2', 'SHFT'),
    ('2027-01-25 19:15:00+00', 'Semana 2', 'KC', 'TH'),
    ('2027-01-28 17:00:00+00', 'Semana 3', 'VIT', 'G2'),
    ('2027-01-28 19:15:00+00', 'Semana 3', 'FNC', 'TH'),
    ('2027-01-29 17:00:00+00', 'Semana 3', 'SHFT', 'VIT'),
    ('2027-01-29 19:15:00+00', 'Semana 3', 'GX', 'MKOI'),
    ('2027-01-30 17:00:00+00', 'Semana 3', 'SK', 'FNC'),
    ('2027-01-30 19:15:00+00', 'Semana 3', 'NAVI', 'KC'),
    ('2027-01-31 14:00:00+00', 'Semana 3', 'GX', 'SHFT'),
    ('2027-01-31 16:15:00+00', 'Semana 3', 'MKOI', 'NAVI'),
    ('2027-01-31 18:30:00+00', 'Semana 3', 'G2', 'FNC'),
    ('2027-02-01 17:00:00+00', 'Semana 3', 'TH', 'SK'),
    ('2027-02-01 19:15:00+00', 'Semana 3', 'KC', 'GX'),
    ('2027-02-04 17:00:00+00', 'Semana 4', 'SK', 'MKOI'),
    ('2027-02-04 19:15:00+00', 'Semana 4', 'FNC', 'NAVI'),
    ('2027-02-05 17:00:00+00', 'Semana 4', 'VIT', 'TH'),
    ('2027-02-05 19:15:00+00', 'Semana 4', 'G2', 'SK'),
    ('2027-02-06 17:00:00+00', 'Semana 4', 'SHFT', 'MKOI'),
    ('2027-02-06 19:15:00+00', 'Semana 4', 'TH', 'GX'),
    ('2027-02-07 14:00:00+00', 'Semana 4', 'SK', 'VIT'),
    ('2027-02-07 16:15:00+00', 'Semana 4', 'GX', 'FNC'),
    ('2027-02-07 18:30:00+00', 'Semana 4', 'MKOI', 'G2'),
    ('2027-02-08 17:00:00+00', 'Semana 4', 'KC', 'SHFT'),
    ('2027-02-08 19:15:00+00', 'Semana 4', 'NAVI', 'TH')
),
resolved as (
  select
    (select id from splits where name = 'LEC Winter 2027') as split_id,
    'regular'::text as stage,
    cal.round_label,
    3::smallint as best_of,
    team_a.id as team_a_id,
    team_b.id as team_b_id,
    cal.scheduled_at
  from cal
  join teams as team_a on team_a.short_name = cal.team_a
  join teams as team_b on team_b.short_name = cal.team_b
),
updated as (
  update series
  set
    stage = resolved.stage,
    round_label = resolved.round_label,
    best_of = resolved.best_of
  from resolved
  where series.split_id = resolved.split_id
    and series.team_a_id = resolved.team_a_id
    and series.team_b_id = resolved.team_b_id
    and series.scheduled_at = resolved.scheduled_at
  returning series.id
)
insert into series (
  split_id, stage, round_label, best_of, team_a_id, team_b_id, scheduled_at
)
select
  resolved.split_id,
  resolved.stage,
  resolved.round_label,
  resolved.best_of,
  resolved.team_a_id,
  resolved.team_b_id,
  resolved.scheduled_at
from resolved
where not exists (
  select 1
  from series
  where series.split_id = resolved.split_id
    and series.team_a_id = resolved.team_a_id
    and series.team_b_id = resolved.team_b_id
    and series.scheduled_at = resolved.scheduled_at
);

do $$
declare
  v_split_id uuid;
  v_calendar_count integer;
begin
  select id into strict v_split_id
  from splits
  where name = 'LEC Winter 2027';

  select count(*) into v_calendar_count
  from series
  where split_id = v_split_id
    and stage = 'regular'
    and round_label in ('Semana 1', 'Semana 2', 'Semana 3', 'Semana 4')
    and scheduled_at >= '2027-01-15 00:00:00+00'
    and scheduled_at < '2027-02-09 00:00:00+00';

  if v_calendar_count <> 41 then
    raise exception 'Se esperaban 41 series regulares y se encontraron %.', v_calendar_count;
  end if;
end
$$;

commit;
