#!/usr/bin/env python3
"""Genera el SQL de estadisticas de jugadores a partir del CSV de Oracle's Elixir.

Solo se procesan los jugadores que tienes en tus assets (carpeta
assets/equipos/<Equipo>/<rol>_<nick>.png), aunque el CSV traiga todas las
ligas y torneos del año. Se agrupa por jugador, año y competicion (LEC, LCK,
MSI, WLDs...) y se guardan tambien los campeones jugados.

Uso (desde la carpeta de la app):
  python tools/generar_stats.py datos_2026.csv --assets assets --out ../sql/11_stats_data.sql

Opciones utiles:
  --season 2026             solo esa temporada (por defecto, todas)
  --leagues LEC,WLDs,MSI      solo esas competiciones (por defecto, todas)
  --alias Nick=playerid       fuerza que un jugador sea ese playerid del CSV
                              (para homonimos o nicks escritos distinto)
"""
import argparse
import csv
import difflib
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

IMG_EXT = {".png", ".webp", ".jpg", ".jpeg"}
SUB_PREFIXES = ("sub", "suplente", "reserva", "bench")
FILE_ROLE = {
    "top": "top",
    "jng": "jng", "jungle": "jng", "jungla": "jng", "jgl": "jng", "jg": "jng",
    "mid": "mid", "middle": "mid",
    "adc": "bot", "bot": "bot", "bottom": "bot",
    "supp": "sup", "sup": "sup", "support": "sup", "soporte": "sup",
}
CSV_POS = {"top": "top", "jng": "jng", "jungle": "jng", "mid": "mid",
           "bot": "bot", "adc": "bot", "sup": "sup", "support": "sup"}


def norm(text: str) -> str:
    return re.sub(r"[\W_]+", "", (text or "").lower())


def num(x):
    try:
        return float(x) if x not in ("", None) else None
    except ValueError:
        return None


def sql_str(s: str) -> str:
    return "'" + s.replace("'", "''") + "'"


def sql_val(v) -> str:
    if v is None:
        return "null"
    if isinstance(v, str):
        return sql_str(v)
    if isinstance(v, float):
        return repr(round(v, 4))
    return str(v)


def roster_from_assets(root: Path):
    """[(ruta_relativa, nick, rol_oracle)] a partir de assets/equipos."""
    out = []
    teams_dir = root / "equipos"
    if not teams_dir.is_dir():
        sys.exit(f"No existe {teams_dir}. Usa --assets con la carpeta assets de la app.")
    for team in sorted(p for p in teams_dir.iterdir() if p.is_dir()):
        for f in sorted(team.iterdir()):
            if not f.is_file() or f.suffix.lower() not in IMG_EXT or f.stem.lower() == "logo":
                continue
            parts = f.stem.split("_")
            if parts[0].lower() in SUB_PREFIXES:
                parts = parts[1:]
            if len(parts) < 2 or parts[0].lower() not in FILE_ROLE:
                print(f"  aviso: no reconozco el rol de {team.name}/{f.name}; se omite")
                continue
            out.append((f.relative_to(root).as_posix(), " ".join(parts[1:]), FILE_ROLE[parts[0].lower()], team.name))
    return out


class Acc:
    """Acumulador de un jugador en una competicion y año."""

    def __init__(self):
        self.games = self.wins = 0
        self.k = self.d = self.a = 0
        self.kda_games = 0
        self.sums = defaultdict(float)
        self.counts = defaultdict(int)
        self.champs = defaultdict(lambda: [0, 0, 0, 0, 0])  # partidas, victorias, k, d, a

    def add(self, r):
        result = num(r.get("result"))
        if result is None:
            return
        win = 1 if result >= 1 else 0
        self.games += 1
        self.wins += win
        k, d, a = num(r.get("kills")), num(r.get("deaths")), num(r.get("assists"))
        if None not in (k, d, a):
            self.k += int(k); self.d += int(d); self.a += int(a)
            self.kda_games += 1
        for col, key in (("dpm", "dpm"), ("cspm", "cspm"), ("vspm", "vspm"), ("damageshare", "damage_share")):
            v = num(r.get(col))
            if v is not None:
                self.sums[key] += v; self.counts[key] += 1
        # GPM = oro total / minutos de partida; si falta, 'earned gpm'
        gold, length = num(r.get("totalgold")), num(r.get("gamelength"))
        gpm = gold / (length / 60) if gold and length else num(r.get("earned gpm"))
        if gpm is not None:
            self.sums["gpm"] += gpm; self.counts["gpm"] += 1
        tk = num(r.get("teamkills"))
        if None not in (k, a) and tk:
            self.sums["kp"] += (k + a) / tk; self.counts["kp"] += 1
        champ = (r.get("champion") or "").strip()
        if champ:
            c = self.champs[champ]
            c[0] += 1; c[1] += win
            if None not in (k, d, a):
                c[2] += int(k); c[3] += int(d); c[4] += int(a)

    def avg(self, key, digits):
        return round(self.sums[key] / self.counts[key], digits) if self.counts[key] else None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("csv_file")
    ap.add_argument("--assets", default="assets")
    ap.add_argument("--out", default="11_stats_data.sql")
    ap.add_argument("--season", type=int)
    ap.add_argument("--leagues", default="")
    ap.add_argument("--alias", action="append", default=[], help="Nick=playerid")
    args = ap.parse_args()

    leagues = {x.strip() for x in args.leagues.split(",") if x.strip()}
    aliases = {}
    for item in args.alias:
        if "=" not in item:
            sys.exit(f"--alias debe tener la forma Nick=playerid (recibido: {item})")
        nick, pid = item.split("=", 1)
        aliases[norm(nick)] = pid.strip()

    roster = roster_from_assets(Path(args.assets))
    wanted = {norm(nick) for _, nick, _, _ in roster}
    print(f"Jugadores en tus assets: {len(roster)}")

    acc = {}                       # (playerid, liga, año) -> Acc
    seen = {}                      # playerid -> info
    all_names = {}                 # nombre normalizado -> nombre (para sugerencias)
    wanted_pids = set(aliases.values())

    with open(args.csv_file, encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)
        need = {"playername", "position", "league", "result", "champion"}
        missing = need - set(reader.fieldnames or [])
        if missing:
            sys.exit(f"Al CSV le faltan columnas: {', '.join(sorted(missing))}. ¿Es el CSV de partidas de Oracle's Elixir?")
        for r in reader:
            if (r.get("position") or "").lower() == "team":
                continue
            name = (r.get("playername") or "").strip()
            if not name:
                continue
            n = norm(name)
            all_names.setdefault(n, name)
            pid = (r.get("playerid") or name).strip()
            if n not in wanted and pid not in wanted_pids:
                continue
            league = (r.get("league") or "").strip()
            if leagues and league not in leagues:
                continue
            year = r.get("year") or (r.get("date") or "")[:4]
            if not str(year).isdigit():
                continue
            if args.season is not None and int(year) != args.season:
                continue
            info = seen.setdefault(pid, {"name": name, "pos": Counter(), "teams": Counter(), "games": 0})
            info["pos"][CSV_POS.get((r.get("position") or "").lower(), "?")] += 1
            info["teams"][r.get("teamname") or "?"] += 1
            info["games"] += 1
            acc.setdefault((pid, league, int(year)), Acc()).add(r)

    by_name = defaultdict(set)
    for pid, info in seen.items():
        by_name[norm(info["name"])].add(pid)

    chosen, notes_missing, notes_ambig = {}, [], []
    for asset, nick, role, team in roster:
        n = norm(nick)
        if n in aliases:
            chosen[asset] = aliases[n]
            continue
        cands = by_name.get(n, set())
        if not cands:
            close = difflib.get_close_matches(n, list(all_names), n=3, cutoff=0.78)
            hint = f" ¿quizá {', '.join(all_names[c] for c in close)}?" if close else ""
            notes_missing.append(f"{nick} ({team}){hint}")
            continue
        pick = None
        if len(cands) == 1:
            pick = next(iter(cands))
        else:
            same_role = [p for p in cands if seen[p]["pos"].most_common(1)[0][0] == role]
            pool = same_role or list(cands)
            pick = max(pool, key=lambda p: seen[p]["games"])
            others = ", ".join(
                f"{seen[p]['name']} [{seen[p]['pos'].most_common(1)[0][0]}, {seen[p]['teams'].most_common(1)[0][0]}, {seen[p]['games']} partidas, id {p}]"
                for p in cands if p != pick)
            notes_ambig.append(
                f"{nick} ({team}): elegido id {pick} [{seen[pick]['pos'].most_common(1)[0][0]}, "
                f"{seen[pick]['teams'].most_common(1)[0][0]}, {seen[pick]['games']} partidas]; otros: {others}")
        chosen[asset] = pick

    season_rows, champ_rows = [], []
    for asset, pid in chosen.items():
        resumen = []
        for (p, league, year), a in sorted(acc.items(), key=lambda kv: (kv[0][2], kv[0][1])):
            if p != pid or a.games == 0:
                continue
            has_k = a.kda_games > 0
            season_rows.append((
                asset, year, league, a.games, a.wins,
                a.k if has_k else None, a.d if has_k else None, a.a if has_k else None,
                a.avg("dpm", 1), a.avg("gpm", 1), a.avg("cspm", 2), a.avg("vspm", 2),
                a.avg("kp", 3), a.avg("damage_share", 3)))
            for champ, (g, w, k, d, asst) in a.champs.items():
                champ_rows.append((asset, year, league, champ, g, w, k if has_k else None, d if has_k else None, asst if has_k else None))
            resumen.append(f"{league} {year}: {a.games}")
        nick = next(n for ass, n, _, _ in roster if ass == asset)
        print(f"  {nick:<14} {', '.join(resumen) if resumen else 'sin partidas en el filtro'}")

    out = ["-- Generado por tools/generar_stats.py. Se puede ejecutar varias veces.", "begin;"]
    if season_rows:
        cols = "image_asset, season, competition, games, wins, kills, deaths, assists, dpm, gpm, cspm, vspm, kp, damage_share"
        vals = ",\n  ".join("(" + ", ".join(sql_val(x) for x in row) + ")" for row in season_rows)
        out.append(f"""
insert into public.player_season_stats
  (player_id, season, competition, games, wins, kills, deaths, assists, dpm, gpm, cspm, vspm, kp, damage_share)
select p.id, v.season::int, v.competition::text, v.games::int, v.wins::int,
       v.kills::int, v.deaths::int, v.assists::int,
       v.dpm::numeric, v.gpm::numeric, v.cspm::numeric, v.vspm::numeric,
       v.kp::numeric, v.damage_share::numeric
from (values
  {vals}
) as v({cols})
join public.players p on p.image_asset = v.image_asset
on conflict (player_id, season, competition) do update set
  games = excluded.games, wins = excluded.wins, kills = excluded.kills,
  deaths = excluded.deaths, assists = excluded.assists, dpm = excluded.dpm,
  gpm = excluded.gpm, cspm = excluded.cspm, vspm = excluded.vspm,
  kp = excluded.kp, damage_share = excluded.damage_share, updated_at = now();""")
    if champ_rows:
        cols = "image_asset, season, competition, champion, games, wins, kills, deaths, assists"
        vals = ",\n  ".join("(" + ", ".join(sql_val(x) for x in row) + ")" for row in champ_rows)
        out.append(f"""
insert into public.player_champion_stats
  (player_id, season, competition, champion, games, wins, kills, deaths, assists)
select p.id, v.season::int, v.competition::text, v.champion::text, v.games::int, v.wins::int,
       v.kills::int, v.deaths::int, v.assists::int
from (values
  {vals}
) as v({cols})
join public.players p on p.image_asset = v.image_asset
on conflict (player_id, season, competition, champion) do update set
  games = excluded.games, wins = excluded.wins, kills = excluded.kills,
  deaths = excluded.deaths, assists = excluded.assists, updated_at = now();""")
    out.append("\ncommit;")

    outp = Path(args.out)
    outp.parent.mkdir(parents=True, exist_ok=True)
    outp.write_text("\n".join(out) + "\n", encoding="utf-8")

    print(f"\nEncontrados: {len(chosen)} de {len(roster)} | filas de estadisticas: {len(season_rows)} | de campeones: {len(champ_rows)}")
    print(f"SQL escrito en {outp}")
    if notes_missing:
        print("\nSIN DATOS EN EL CSV (nick distinto, novato o sin partidas en ese filtro):")
        for n in notes_missing:
            print(f"  - {n}")
        print("  Si es un nick escrito distinto: --alias Nick=playerid")
    if notes_ambig:
        print("\nHOMONIMOS (revisa que el elegido es el jugador correcto):")
        for n in notes_ambig:
            print(f"  - {n}")


if __name__ == "__main__":
    main()