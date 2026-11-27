#!/usr/bin/env python3
"""Genera el SQL de carga (equipos, jugadores y plantillas) leyendo tus assets.

Estructura esperada:
  assets/equipos/<Nombre_Equipo>/logo.png
  assets/equipos/<Nombre_Equipo>/<rol>_<nick>.png        titulares  (adc_kaliste.png)
  assets/equipos/<Nombre_Equipo>/sub_<rol>_<nick>.png    suplentes  (opcional)

Uso, desde la carpeta de la app Flutter:
  python tools/generar_seed.py --assets assets --out ../sql/01b_seed.sql

Despues pega el contenido del .sql en el SQL Editor de Supabase.
Las rutas guardadas en la base de datos son relativas a la carpeta assets/
(por ejemplo 'equipos/Karmine_Corp/logo.png').
"""
import argparse
import sys
from collections import Counter
from pathlib import Path

IMG_EXT = {".png", ".webp", ".jpg", ".jpeg"}
ROLES = {
    "top": "TOP",
    "jungle": "JUNGLE", "jungla": "JUNGLE", "jng": "JUNGLE", "jgl": "JUNGLE", "jg": "JUNGLE",
    "mid": "MID", "middle": "MID",
    "adc": "ADC", "bot": "ADC", "bottom": "ADC",
    "support": "SUPPORT", "sup": "SUPPORT", "supp": "SUPPORT", "soporte": "SUPPORT",
}
SUB_PREFIXES = ("sub", "suplente", "reserva", "bench")
ROLE_ORDER = ["TOP", "JUNGLE", "MID", "ADC", "SUPPORT"]


def q(text: str) -> str:
    """Escapa un texto para usarlo como literal SQL."""
    return "'" + text.replace("'", "''") + "'"


def guess_short(name: str) -> str:
    words = name.split()
    if len(words) > 1:
        return "".join(w[0] for w in words).upper()[:4]
    return name[:3].upper()


def parse_player(stem: str):
    """'adc_kaliste' -> ('ADC', 'Kaliste', True). 'sub_top_x' -> ('TOP', 'X', False)."""
    parts = stem.split("_")
    starter = True
    if parts[0].lower() in SUB_PREFIXES:
        starter = False
        parts = parts[1:]
    if len(parts) < 2:
        return None
    role = ROLES.get(parts[0].lower())
    nick = " ".join(parts[1:]).strip()
    if role is None or not nick:
        return None
    return role, nick[:1].upper() + nick[1:], starter


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--assets", default="assets", help="carpeta assets de la app (por defecto: assets)")
    ap.add_argument("--out", default="01b_seed.sql", help="archivo SQL de salida")
    ap.add_argument("--split", default="LEC Winter 2027", help="nombre exacto del split en la tabla splits")
    args = ap.parse_args()

    root = Path(args.assets)
    teams_dir = root / "equipos"
    if not teams_dir.is_dir():
        sys.exit(f"No existe la carpeta {teams_dir}. Ejecuta el script desde la carpeta de la app o usa --assets.")

    sql = ["begin;"]
    warnings = []
    pubspec = []
    n_teams = n_players = 0

    if (root / "lec").is_dir():
        pubspec.append(f"    - {(root / 'lec').as_posix()}/")

    for team_dir in sorted(p for p in teams_dir.iterdir() if p.is_dir()):
        name = team_dir.name.replace("_", " ")
        pubspec.append(f"    - {team_dir.as_posix()}/")
        files = sorted(f for f in team_dir.iterdir() if f.is_file() and f.suffix.lower() in IMG_EXT)
        logo = next((f for f in files if f.stem.lower() == "logo"), None)
        if logo is None:
            warnings.append(f"{team_dir.name}: no hay logo.* -> equipo omitido")
            continue

        logo_rel = logo.relative_to(root).as_posix()
        short = guess_short(name)
        sql.append(f"\n-- {name}")
        sql.append(
            f"insert into teams (name, short_name, logo_asset) "
            f"values ({q(name)}, {q(short)}, {q(logo_rel)});"
        )
        n_teams += 1
        warnings.append(f"{name}: short_name provisional '{short}' (revisalo en el SQL)")

        starter_roles = Counter()
        for f in files:
            if f == logo:
                continue
            parsed = parse_player(f.stem)
            if parsed is None:
                warnings.append(f"{team_dir.name}/{f.name}: no reconozco el rol -> omitido")
                continue
            role, nick, starter = parsed
            if starter:
                starter_roles[role] += 1
            img_rel = f.relative_to(root).as_posix()
            sql.append(f"insert into players (nickname, image_asset) values ({q(nick)}, {q(img_rel)});")
            sql.append(
                "insert into rosters (split_id, team_id, player_id, role, is_starter)\n"
                f"select (select id from splits where name = {q(args.split)}),\n"
                f"       (select id from teams where logo_asset = {q(logo_rel)}),\n"
                f"       (select id from players where image_asset = {q(img_rel)}),\n"
                f"       {q(role)}, {'true' if starter else 'false'};"
            )
            n_players += 1

        for role in ROLE_ORDER:
            if starter_roles[role] != 1:
                warnings.append(f"{name}: titulares en {role} = {starter_roles[role]} (deberia ser 1)")

    sql.append("\ncommit;")
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(sql) + "\n", encoding="utf-8")

    print(f"Equipos: {n_teams} | Jugadores: {n_players} | SQL escrito en {args.out}\n")
    if warnings:
        print("REVISAR:")
        for w in warnings:
            print(f"  - {w}")
    print("\nPega esto en pubspec.yaml, dentro de 'flutter:' -> 'assets:' (Flutter no es recursivo):")
    print("  assets:")
    print("\n".join(pubspec))


if __name__ == "__main__":
    main()