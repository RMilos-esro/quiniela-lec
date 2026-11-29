#!/usr/bin/env python3
"""Genera el SQL del calendario a partir de un CSV.

CSV con cabecera (separador ; o ,), una fila por serie:

  fecha,hora,equipo_a,equipo_b,ronda,fase,bo
  2027-01-15,18:00,FNC,G2,Semana 1,regular,3

- fecha: AAAA-MM-DD o DD/MM/AAAA.   hora: HH:MM en horario de Madrid.
- equipo_a / equipo_b: el short_name del equipo (el que guardaste en la tabla
  teams). Vacios si el cruce aun no se conoce (solo permitido en playoffs).
- fase: regular o playoffs.   bo: 3 o 5.

Uso:
  python tools/generar_calendario.py calendario.csv --out ../sql/05_calendario.sql
"""
import argparse
import csv
import sys
from datetime import datetime, timezone
from pathlib import Path

try:
    from zoneinfo import ZoneInfo, ZoneInfoNotFoundError
except ImportError:  # pragma: no cover
    sys.exit("Necesitas Python 3.9 o superior.")


def q(text: str) -> str:
    return "'" + text.replace("'", "''") + "'"


def parse_when(fecha: str, hora: str, tz) -> datetime:
    for fmt in ("%Y-%m-%d", "%d/%m/%Y"):
        try:
            day = datetime.strptime(fecha.strip(), fmt)
            break
        except ValueError:
            continue
    else:
        raise ValueError(f"fecha no valida: '{fecha}'")
    h, m = hora.strip().split(":")[:2]
    local = day.replace(hour=int(h), minute=int(m), tzinfo=tz)
    return local.astimezone(timezone.utc)


def team_sql(short: str) -> str:
    short = short.strip()
    if not short:
        return "null"
    return f"(select id from teams where short_name = {q(short)})"


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("csv_file")
    ap.add_argument("--out", default="05_calendario.sql")
    ap.add_argument("--split", default="LEC Winter 2027")
    args = ap.parse_args()

    try:
        tz = ZoneInfo("Europe/Madrid")
    except ZoneInfoNotFoundError:
        sys.exit("En Windows hace falta la base de zonas horarias: pip install tzdata")

    text = Path(args.csv_file).read_text(encoding="utf-8-sig")
    delimiter = ";" if ";" in text.splitlines()[0] else ","
    rows = list(csv.DictReader(text.splitlines(), delimiter=delimiter))

    sql = ["begin;"]
    errors = []
    seen = set()
    for n, r in enumerate(rows, start=2):
        try:
            when = parse_when(r["fecha"], r["hora"], tz)
            fase = r["fase"].strip().lower()
            bo = int(r["bo"])
            a, b = r["equipo_a"].strip(), r["equipo_b"].strip()
            ronda = r["ronda"].strip()
            if fase not in ("regular", "playoffs"):
                raise ValueError(f"fase '{fase}' no valida (regular o playoffs)")
            if bo not in (3, 5):
                raise ValueError(f"bo '{bo}' no valido (3 o 5)")
            if fase == "regular" and (not a or not b):
                raise ValueError("en liga regular hacen falta los dos equipos")
            if a and a == b:
                raise ValueError("equipo_a y equipo_b son iguales")
            key = (when, a, b)
            if a and b and key in seen:
                raise ValueError("serie duplicada")
            seen.add(key)
        except (KeyError, ValueError) as e:
            errors.append(f"Fila {n}: {e}")
            continue

        utc = when.strftime("%Y-%m-%d %H:%M:%S+00")
        sql.append(
            "insert into series (split_id, stage, round_label, best_of, team_a_id, team_b_id, scheduled_at)\n"
            f"select (select id from splits where name = {q(args.split)}),\n"
            f"       {q(fase)}, {q(ronda)}, {bo}, {team_sql(a)}, {team_sql(b)}, {q(utc)};"
        )

    if errors:
        print("ERRORES (no se ha escrito nada):")
        print("\n".join(f"  - {e}" for e in errors))
        sys.exit(1)

    sql.append(
        "\ndo $$ begin\n"
        "  if exists (select 1 from series where stage = 'regular'\n"
        "             and (team_a_id is null or team_b_id is null)) then\n"
        "    raise exception 'Hay series de liga regular con un equipo desconocido: revisa los short_name';\n"
        "  end if;\n"
        "end $$;\n\ncommit;"
    )
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(sql) + "\n", encoding="utf-8")
    print(f"{len(rows)} series -> {out}")


if __name__ == "__main__":
    main()
