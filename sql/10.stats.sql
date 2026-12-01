-- Estadisticas de jugadores (se cargan con tools/generar_stats.py).
begin;

create table if not exists public.player_season_stats (
  player_id uuid not null references public.players on delete cascade,
  season int not null,
  competition text not null,             -- 'LEC', 'LCK', 'MSI', 'WLDs'...
  games int not null,
  wins int not null,
  kills int, deaths int, assists int,    -- totales (para calcular el KDA)
  dpm numeric(7,1), gpm numeric(7,1),
  cspm numeric(5,2), vspm numeric(5,2),
  kp numeric(4,3), damage_share numeric(4,3),
  updated_at timestamptz not null default now(),
  primary key (player_id, season, competition)
);

create table if not exists public.player_champion_stats (
  player_id uuid not null references public.players on delete cascade,
  season int not null,
  competition text not null,
  champion text not null,
  games int not null,
  wins int not null,
  kills int, deaths int, assists int,
  updated_at timestamptz not null default now(),
  primary key (player_id, season, competition, champion)
);

-- Solo lectura desde la app; las cargas se hacen desde el SQL Editor.
alter table public.player_season_stats enable row level security;
alter table public.player_champion_stats enable row level security;
drop policy if exists "read player stats" on public.player_season_stats;
create policy "read player stats" on public.player_season_stats
  for select to authenticated using (true);
drop policy if exists "read champion stats" on public.player_champion_stats;
create policy "read champion stats" on public.player_champion_stats
  for select to authenticated using (true);
grant select on table public.player_season_stats, public.player_champion_stats to authenticated;

commit;
