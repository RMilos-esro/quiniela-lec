begin;

-- Proteccion: este seed no es idempotente; ejecutarlo dos veces duplicaria
-- equipos y jugadores y rompe los subselects. Si ya hay datos, se aborta.
do $$ begin
  if exists (select 1 from public.teams) then
    raise exception 'El seed ya esta aplicado (public.teams no esta vacia)';
  end if;
end $$;

-- Fnatic
insert into teams (name, short_name, logo_asset) values ('Fnatic', 'FNC', 'equipos/Fnatic/logo.png');
insert into players (nickname, image_asset) values ('Doggo', 'equipos/Fnatic/adc_doggo.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Fnatic/logo.png'),
       (select id from players where image_asset = 'equipos/Fnatic/adc_doggo.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Yike', 'equipos/Fnatic/jng_yike.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Fnatic/logo.png'),
       (select id from players where image_asset = 'equipos/Fnatic/jng_yike.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Vladi', 'equipos/Fnatic/mid_vladi.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Fnatic/logo.png'),
       (select id from players where image_asset = 'equipos/Fnatic/mid_vladi.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Labrov', 'equipos/Fnatic/supp_labrov.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Fnatic/logo.png'),
       (select id from players where image_asset = 'equipos/Fnatic/supp_labrov.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Soboro', 'equipos/Fnatic/top_soboro.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Fnatic/logo.png'),
       (select id from players where image_asset = 'equipos/Fnatic/top_soboro.png'),
       'TOP', true;

-- G2
insert into teams (name, short_name, logo_asset) values ('G2', 'G2', 'equipos/G2/logo.png');
insert into players (nickname, image_asset) values ('Hans sama', 'equipos/G2/adc_hans_sama.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/G2/logo.png'),
       (select id from players where image_asset = 'equipos/G2/adc_hans_sama.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Lyncas', 'equipos/G2/jng_lyncas.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/G2/logo.png'),
       (select id from players where image_asset = 'equipos/G2/jng_lyncas.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Caps', 'equipos/G2/mid_caps.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/G2/logo.png'),
       (select id from players where image_asset = 'equipos/G2/mid_caps.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Mikyx', 'equipos/G2/supp_mikyx.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/G2/logo.png'),
       (select id from players where image_asset = 'equipos/G2/supp_mikyx.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Rooster', 'equipos/G2/top_rooster.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/G2/logo.png'),
       (select id from players where image_asset = 'equipos/G2/top_rooster.png'),
       'TOP', true;

-- GiantX
insert into teams (name, short_name, logo_asset) values ('GiantX', 'GX', 'equipos/GiantX/logo.png');
insert into players (nickname, image_asset) values ('Harpoon', 'equipos/GiantX/adc_harpoon.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/GiantX/logo.png'),
       (select id from players where image_asset = 'equipos/GiantX/adc_harpoon.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Thayger', 'equipos/GiantX/jng_thayger.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/GiantX/logo.png'),
       (select id from players where image_asset = 'equipos/GiantX/jng_thayger.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Feisty', 'equipos/GiantX/mid_feisty.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/GiantX/logo.png'),
       (select id from players where image_asset = 'equipos/GiantX/mid_feisty.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Piero', 'equipos/GiantX/supp_piero.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/GiantX/logo.png'),
       (select id from players where image_asset = 'equipos/GiantX/supp_piero.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Myrwn', 'equipos/GiantX/top_myrwn.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/GiantX/logo.png'),
       (select id from players where image_asset = 'equipos/GiantX/top_myrwn.png'),
       'TOP', true;

-- Karmine Corp
insert into teams (name, short_name, logo_asset) values ('Karmine Corp', 'KC', 'equipos/Karmine_Corp/logo.png');
insert into players (nickname, image_asset) values ('Caliste', 'equipos/Karmine_Corp/adc_caliste.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Karmine_Corp/logo.png'),
       (select id from players where image_asset = 'equipos/Karmine_Corp/adc_caliste.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Skewmond', 'equipos/Karmine_Corp/jng_skewmond.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Karmine_Corp/logo.png'),
       (select id from players where image_asset = 'equipos/Karmine_Corp/jng_skewmond.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Kyeahoo', 'equipos/Karmine_Corp/mid_kyeahoo.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Karmine_Corp/logo.png'),
       (select id from players where image_asset = 'equipos/Karmine_Corp/mid_kyeahoo.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Busio', 'equipos/Karmine_Corp/supp_busio.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Karmine_Corp/logo.png'),
       (select id from players where image_asset = 'equipos/Karmine_Corp/supp_busio.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Canna', 'equipos/Karmine_Corp/top_canna.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Karmine_Corp/logo.png'),
       (select id from players where image_asset = 'equipos/Karmine_Corp/top_canna.png'),
       'TOP', true;

-- MKoi
insert into teams (name, short_name, logo_asset) values ('Movistar Koi', 'MKOI', 'equipos/MKoi/logo.png');
insert into players (nickname, image_asset) values ('Carzzy', 'equipos/MKoi/adc_carzzy.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/MKoi/logo.png'),
       (select id from players where image_asset = 'equipos/MKoi/adc_carzzy.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Elyoya', 'equipos/MKoi/jng_elyoya.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/MKoi/logo.png'),
       (select id from players where image_asset = 'equipos/MKoi/jng_elyoya.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Jojopyun', 'equipos/MKoi/mid_jojopyun.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/MKoi/logo.png'),
       (select id from players where image_asset = 'equipos/MKoi/mid_jojopyun.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Alvaro', 'equipos/MKoi/supp_alvaro.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/MKoi/logo.png'),
       (select id from players where image_asset = 'equipos/MKoi/supp_alvaro.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Brokenblade', 'equipos/MKoi/top_brokenblade.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/MKoi/logo.png'),
       (select id from players where image_asset = 'equipos/MKoi/top_brokenblade.png'),
       'TOP', true;

-- Navi
insert into teams (name, short_name, logo_asset) values ('Navi', 'NAVI', 'equipos/Navi/logo.png');
insert into players (nickname, image_asset) values ('Supa', 'equipos/Navi/adc_supa.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Navi/logo.png'),
       (select id from players where image_asset = 'equipos/Navi/adc_supa.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Rhilech', 'equipos/Navi/jng_rhilech.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Navi/logo.png'),
       (select id from players where image_asset = 'equipos/Navi/jng_rhilech.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Karis', 'equipos/Navi/mid_karis.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Navi/logo.png'),
       (select id from players where image_asset = 'equipos/Navi/mid_karis.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Parus', 'equipos/Navi/supp_parus.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Navi/logo.png'),
       (select id from players where image_asset = 'equipos/Navi/supp_parus.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Zest', 'equipos/Navi/top_zest.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Navi/logo.png'),
       (select id from players where image_asset = 'equipos/Navi/top_zest.png'),
       'TOP', true;

-- Shifters
insert into teams (name, short_name, logo_asset) values ('Shifters', 'SHFT', 'equipos/Shifters/logo.png');
insert into players (nickname, image_asset) values ('Samd', 'equipos/Shifters/adc_samd.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Shifters/logo.png'),
       (select id from players where image_asset = 'equipos/Shifters/adc_samd.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Daglas', 'equipos/Shifters/jng_daglas.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Shifters/logo.png'),
       (select id from players where image_asset = 'equipos/Shifters/jng_daglas.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Kamiloo', 'equipos/Shifters/mid_kamiloo.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Shifters/logo.png'),
       (select id from players where image_asset = 'equipos/Shifters/mid_kamiloo.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Fleshy', 'equipos/Shifters/supp_fleshy.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Shifters/logo.png'),
       (select id from players where image_asset = 'equipos/Shifters/supp_fleshy.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Adam', 'equipos/Shifters/top_adam.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Shifters/logo.png'),
       (select id from players where image_asset = 'equipos/Shifters/top_adam.png'),
       'TOP', true;

-- SK
insert into teams (name, short_name, logo_asset) values ('SK', 'SK', 'equipos/SK/logo.png');
insert into players (nickname, image_asset) values ('3xa', 'equipos/SK/adc_3xa.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/SK/logo.png'),
       (select id from players where image_asset = 'equipos/SK/adc_3xa.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Zicssi', 'equipos/SK/jng_zicssi.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/SK/logo.png'),
       (select id from players where image_asset = 'equipos/SK/jng_zicssi.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Slowq', 'equipos/SK/mid_slowq.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/SK/logo.png'),
       (select id from players where image_asset = 'equipos/SK/mid_slowq.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Lospa', 'equipos/SK/supp_lospa.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/SK/logo.png'),
       (select id from players where image_asset = 'equipos/SK/supp_lospa.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Kryze', 'equipos/SK/top_kryze.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/SK/logo.png'),
       (select id from players where image_asset = 'equipos/SK/top_kryze.png'),
       'TOP', true;

-- Team Heretics
insert into teams (name, short_name, logo_asset) values ('Team Heretics', 'TH', 'equipos/Team_Heretics/logo.png');
insert into players (nickname, image_asset) values ('Hype', 'equipos/Team_Heretics/adc_hype.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Heretics/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Heretics/adc_hype.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Razork', 'equipos/Team_Heretics/jng_razork.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Heretics/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Heretics/jng_razork.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Jackies', 'equipos/Team_Heretics/mid_jackies.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Heretics/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Heretics/mid_jackies.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Jun', 'equipos/Team_Heretics/supp_jun.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Heretics/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Heretics/supp_jun.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Tracyn', 'equipos/Team_Heretics/top_tracyn.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Heretics/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Heretics/top_tracyn.png'),
       'TOP', true;

-- Team Vitality
insert into teams (name, short_name, logo_asset) values ('Team Vitality', 'VIT', 'equipos/Team_Vitality/logo.png');
insert into players (nickname, image_asset) values ('Jopa', 'equipos/Team_Vitality/adc_jopa.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Vitality/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Vitality/adc_jopa.png'),
       'ADC', true;
insert into players (nickname, image_asset) values ('Sheo', 'equipos/Team_Vitality/jng_sheo.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Vitality/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Vitality/jng_sheo.png'),
       'JUNGLE', true;
insert into players (nickname, image_asset) values ('Guti', 'equipos/Team_Vitality/mid_guti.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Vitality/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Vitality/mid_guti.png'),
       'MID', true;
insert into players (nickname, image_asset) values ('Targamas', 'equipos/Team_Vitality/supp_targamas.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Vitality/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Vitality/supp_targamas.png'),
       'SUPPORT', true;
insert into players (nickname, image_asset) values ('Gakgos', 'equipos/Team_Vitality/top_gakgos.png');
insert into rosters (split_id, team_id, player_id, role, is_starter)
select (select id from splits where name = 'LEC Winter 2027'),
       (select id from teams where logo_asset = 'equipos/Team_Vitality/logo.png'),
       (select id from players where image_asset = 'equipos/Team_Vitality/top_gakgos.png'),
       'TOP', true;

commit;
