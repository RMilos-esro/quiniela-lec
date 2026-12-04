-- Estado equivalente al que dejan 02..09 sobre un Supabase (para pruebas locales).
create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
grant usage on schema public to anon, authenticated, service_role;
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
alter default privileges in schema public grant execute on functions to anon, authenticated, service_role;

create schema auth;
create table auth.users (id uuid primary key default gen_random_uuid(), email text, raw_user_meta_data jsonb default '{}');
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
create function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb $$;
grant usage on schema auth to anon, authenticated;
grant execute on function auth.uid(), auth.jwt() to anon, authenticated;

-- 01a (supuesto)
create table public.splits (id uuid primary key default gen_random_uuid(), name text not null unique, starts_at timestamptz not null);
create table public.teams (id uuid primary key default gen_random_uuid(), name text not null, short_name text not null, logo_asset text not null);
create table public.players (id uuid primary key default gen_random_uuid(), nickname text not null, image_asset text);
create table public.rosters (split_id uuid references public.splits, team_id uuid references public.teams, player_id uuid references public.players, role text, is_starter boolean);
create table public.profiles (id uuid primary key references auth.users on delete cascade, username text not null, is_admin boolean not null default false);
alter table public.splits enable row level security; alter table public.teams enable row level security;
alter table public.players enable row level security; alter table public.rosters enable row level security;
alter table public.profiles enable row level security;
create policy quiniela_read_own_profile on public.profiles for select to authenticated using ((select auth.uid()) = id);
create policy quiniela_update_own_profile on public.profiles for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);
create policy r1 on public.splits for select to authenticated using (true);
create policy r2 on public.teams for select to authenticated using (true);
create policy r3 on public.players for select to authenticated using (true);
create policy r4 on public.rosters for select to authenticated using (true);
create unique index profiles_username_lower_idx on public.profiles (lower(username));

-- 04
create table public.point_events (id bigint generated always as identity primary key, user_id uuid not null references public.profiles, split_id uuid not null references public.splits, ref_key text not null, reason text not null, points int not null, created_at timestamptz not null default now(), unique (user_id, ref_key));
alter table public.point_events enable row level security;
create policy "own points" on public.point_events for select to authenticated using (user_id = auth.uid());
create table public.preseason_picks (user_id uuid not null references public.profiles, split_id uuid not null references public.splits, champion_team_id uuid not null references public.teams, playoff_team_ids uuid[] not null, updated_at timestamptz not null default now(), primary key (user_id, split_id), check (cardinality(playoff_team_ids) = 6 and champion_team_id = any(playoff_team_ids)));
alter table public.preseason_picks enable row level security;
create policy "own picks" on public.preseason_picks for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
-- 05
create table public.series (id uuid primary key default gen_random_uuid(), split_id uuid not null references public.splits, stage text not null check (stage in ('regular','playoffs')), round_label text, best_of smallint not null check (best_of in (3,5)), team_a_id uuid references public.teams, team_b_id uuid references public.teams, scheduled_at timestamptz not null, status text not null default 'scheduled' check (status in ('scheduled','live','finished')), score_a smallint, score_b smallint, winner_id uuid references public.teams, unique (split_id, team_a_id, team_b_id, scheduled_at));
alter table public.series enable row level security;
create policy "read series" on public.series for select to authenticated using (true);
create view public.standings as select split_id, team_a_id as team_id from public.series;
-- 07
create table public.scoring_rules (stage text primary key, winner_points int not null, exact_score_points int not null);
insert into public.scoring_rules values ('regular', 3, 2), ('playoffs', 3, 3);
alter table public.scoring_rules enable row level security;
create policy "read rules" on public.scoring_rules for select to authenticated using (true);
create table public.predictions (id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles, series_id uuid not null references public.series, predicted_winner_id uuid not null references public.teams, predicted_loser_wins smallint not null, created_at timestamptz not null default now(), updated_at timestamptz not null default now(), unique (user_id, series_id));
alter table public.predictions enable row level security;
create policy "own predictions" on public.predictions for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
-- 08
create table public.leagues (id uuid primary key default gen_random_uuid(), name text not null, description text, invite_code text unique not null default upper(substr(md5(random()::text), 1, 6)), owner_id uuid not null references public.profiles, is_private boolean not null default true, created_at timestamptz not null default now());
create table public.league_members (league_id uuid not null references public.leagues on delete cascade, user_id uuid not null references public.profiles on delete cascade, role text not null default 'member' check (role in ('owner','admin','member')), joined_at timestamptz not null default now(), primary key (league_id, user_id));
alter table public.leagues enable row level security; alter table public.league_members enable row level security;
-- 10
create table public.player_season_stats (player_id uuid not null references public.players on delete cascade, season int not null, competition text not null, games int not null, wins int not null, primary key (player_id, season, competition));
create table public.player_champion_stats (player_id uuid not null references public.players on delete cascade, season int not null, competition text not null, champion text not null, games int not null, wins int not null, primary key (player_id, season, competition, champion));
alter table public.player_season_stats enable row level security; alter table public.player_champion_stats enable row level security;
create policy "read player stats" on public.player_season_stats for select to authenticated using (true);
create policy "read champion stats" on public.player_champion_stats for select to authenticated using (true);

-- Firmas de las funciones ANTERIORES (cuerpo vacio): comprueba que "create or replace" las acepta.
create function public.is_league_member(p_league uuid) returns boolean language sql as 'select false';
create function public.create_league(p_name text, p_description text default null) returns uuid language sql as 'select null::uuid';
create function public.join_league(p_code text) returns uuid language sql as 'select null::uuid';
create function public.leave_league(p_league uuid) returns void language sql as 'select';
create function public.delete_league(p_league uuid) returns void language sql as 'select';
create function public.league_leaderboard(p_league uuid, p_split uuid) returns table (rank bigint, user_id uuid, username text, points bigint, hits bigint, exacts bigint) language sql as 'select 1::bigint, null::uuid, null::text, 1::bigint, 1::bigint, 1::bigint where false';
create function public.global_leaderboard(p_split uuid) returns table (rank bigint, user_id uuid, username text, points bigint, hits bigint, exacts bigint) language sql as 'select 1::bigint, null::uuid, null::text, 1::bigint, 1::bigint, 1::bigint where false';
create function public.league_picks(p_league uuid, p_split uuid) returns table (user_id uuid, username text, series_id uuid, predicted_winner_id uuid, predicted_loser_wins int) language sql as 'select null::uuid, null::text, null::uuid, null::uuid, 1 where false';
create function public.league_preseason_picks(p_league uuid, p_split uuid) returns table (user_id uuid, username text, champion_team_id uuid, playoff_team_ids uuid[]) language sql as 'select null::uuid, null::text, null::uuid, null::uuid[] where false';
create function public.admin_set_result(p_series uuid, p_score_a int, p_score_b int) returns void language sql as 'select';
create function public.admin_clear_result(p_series uuid) returns void language sql as 'select';
create function public.admin_update_series(p_series uuid, p_scheduled_at timestamptz, p_team_a uuid, p_team_b uuid) returns void language sql as 'select';
create function public.admin_score_preseason(p_split uuid, p_champion uuid, p_playoffs uuid[]) returns void language sql as 'select';
create function public.score_series(p_series uuid) returns void language sql as 'select';
create function public.validate_prediction() returns trigger language plpgsql as $$ begin return new; end $$;
create function public.lock_preseason() returns trigger language plpgsql as $$ begin return new; end $$;
create function public._ensure_profile(p_user_id uuid, p_preferred_username text) returns void language plpgsql security definer set search_path = '' as $$
begin insert into public.profiles (id, username) values (p_user_id, coalesce(p_preferred_username, 'x_' || p_user_id)) on conflict do nothing; end $$;
create function public.ensure_profile() returns void language sql as 'select';
create function public.handle_new_auth_user() returns trigger language plpgsql security definer set search_path = '' as $$
begin perform public._ensure_profile(new.id, split_part(new.email, '@', 1)); return new; end $$;
create trigger prediction_check before insert or update on public.predictions for each row execute function public.validate_prediction();
create trigger preseason_lock before insert or update on public.preseason_picks for each row execute function public.lock_preseason();
create trigger ensure_profile_after_auth_user_insert after insert on auth.users for each row execute function public.handle_new_auth_user();

create policy "see my leagues" on public.leagues for select to authenticated using (public.is_league_member(id));
create policy "see members of my leagues" on public.league_members for select to authenticated using (public.is_league_member(league_id));
