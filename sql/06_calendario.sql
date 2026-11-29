begin;
insert into series (split_id, stage, round_label, best_of, team_a_id, team_b_id, scheduled_at)
select (select id from splits where name = 'LEC Winter 2027'),
       'regular', 'Semana 1 (EJEMPLO)', 3, (select id from teams where short_name = 'FNC'), (select id from teams where short_name = 'G2'), '2027-01-15 17:00:00+00';
insert into series (split_id, stage, round_label, best_of, team_a_id, team_b_id, scheduled_at)
select (select id from splits where name = 'LEC Winter 2027'),
       'regular', 'Semana 1 (EJEMPLO)', 3, (select id from teams where short_name = 'KC'), (select id from teams where short_name = 'VIT'), '2027-01-15 18:00:00+00';
insert into series (split_id, stage, round_label, best_of, team_a_id, team_b_id, scheduled_at)
select (select id from splits where name = 'LEC Winter 2027'),
       'playoffs', 'Playoffs · Ronda 1 (EJEMPLO)', 5, null, null, '2027-02-20 17:00:00+00';

do $$ begin
  if exists (select 1 from series where stage = 'regular'
             and (team_a_id is null or team_b_id is null)) then
    raise exception 'Hay series de liga regular con un equipo desconocido: revisa los short_name';
  end if;
end $$;

commit;
