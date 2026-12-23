#!/usr/bin/env python3
"""Build WildInfo's extra NPC scout data (stats, armor fallback, pet families).

This writes:
  Wildspark/Modules/WildInfo/Abilities/Database/runtime/scout_data.lua

Inputs:
  --cmangos-sql    cMaNGOS classic-db full SQL dump (creature_template rows)
  --expected-stat  Wago.Tools ExpectedStat CSV (creature armor by level)
  --pets           FWoW-Research data/foreverdb/Pets.jsonl (ForeverDB.net pets)

Sources:
  cMaNGOS classic-db (GPL-3.0): armor, school/mechanic immunity masks,
  resistances and creature family for classic creature entries.
  Wago.Tools ExpectedStat (game data): fallback creature armor by level.
  ForeverDB.net pet data via FWoW-Research Pets.jsonl (GPL-3.0 with the
  ForeverDB.net attribution term): tameable beasts, family abilities and ranks.
"""

import argparse
import csv
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUT = (
    ROOT
    / "Wildspark"
    / "Modules"
    / "WildInfo"
    / "Abilities"
    / "Database"
    / "runtime"
    / "scout_data.lua"
)


def lua_string(text):
    out = ['"']
    for ch in str(text):
        code = ord(ch)
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif ch == "\n":
            out.append("\\n")
        elif ch == "\r":
            out.append("\\r")
        elif ch == "\t":
            out.append("\\t")
        elif code < 32:
            out.append("\\%03d" % code)
        else:
            out.append(ch)
    out.append('"')
    return "".join(out)


def parse_values(text, pos):
    """Parse one MySQL VALUES tuple starting at text[pos] == '['."""
    assert text[pos] == "("
    pos += 1
    values = []
    while True:
        while pos < len(text) and text[pos].isspace():
            pos += 1
        if text[pos] == "'":
            pos += 1
            buf = []
            while pos < len(text):
                ch = text[pos]
                if ch == "\\":
                    buf.append(text[pos + 1])
                    pos += 2
                    continue
                if ch == "'":
                    if pos + 1 < len(text) and text[pos + 1] == "'":
                        buf.append("'")
                        pos += 2
                        continue
                    pos += 1
                    break
                buf.append(ch)
                pos += 1
            values.append("".join(buf))
        else:
            start = pos
            while pos < len(text) and text[pos] not in ",)":
                pos += 1
            token = text[start:pos].strip()
            if token.upper() == "NULL":
                values.append(None)
            else:
                try:
                    values.append(int(token))
                except ValueError:
                    try:
                        values.append(float(token))
                    except ValueError:
                        values.append(token)
        while pos < len(text) and text[pos].isspace():
            pos += 1
        if text[pos] == ",":
            pos += 1
            continue
        if text[pos] == ")":
            return values, pos + 1
        raise ValueError("Unexpected character in SQL values at %d" % pos)


def parse_cmangos_creature_templates(sql_path):
    text = sql_path.read_text(encoding="utf-8", errors="replace")
    table = "creature_template"
    match = re.search(
        r"CREATE TABLE `" + re.escape(table) + r"` \((.*?)\) ENGINE", text, re.S
    )
    if not match:
        raise SystemExit("creature_template schema not found in %s" % sql_path)
    columns = re.findall(r"^  `([^`]+)`", match.group(1), re.M)
    insert_re = re.compile(r"INSERT INTO `" + re.escape(table) + r"` VALUES")
    rows = {}
    for insert in insert_re.finditer(text):
        pos = insert.end()
        while pos < len(text):
            while pos < len(text) and (text[pos].isspace() or text[pos] == ","):
                pos += 1
            if pos >= len(text) or text[pos] != "(":
                break
            values, pos = parse_values(text, pos)
            row = dict(zip(columns, values))
            entry = row.get("Entry")
            if isinstance(entry, int):
                rows[entry] = row
    if not rows:
        raise SystemExit("No creature_template rows found in %s" % sql_path)
    return rows


def parse_expected_armor(csv_path):
    by_level = {}
    with csv_path.open(encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        for row in reader:
            try:
                level = int(float(row.get("Lvl", "")))
                armor = float(row.get("CreatureArmor", ""))
            except (TypeError, ValueError):
                continue
            if 1 <= level <= 63 and level not in by_level:
                by_level[level] = max(0, int(round(armor)))
    missing = [level for level in range(1, 64) if level not in by_level]
    if missing:
        print("Warning: ExpectedStat is missing levels:", missing)
    return [by_level.get(level, 0) for level in range(1, 64)]


def parse_pets(jsonl_path):
    families = {}
    beasts = {}
    with jsonl_path.open(encoding="utf-8") as handle:
        for line in handle:
            line = line.strip()
            if not line:
                continue
            record = json.loads(line)
            table = record.get("table")
            value = record.get("value") or {}
            try:
                key = int(record.get("key"))
            except (TypeError, ValueError):
                continue
            if table == "petFamilies":
                abilities = []
                for ability in value.get("abilities", []):
                    name = ability.get("n") or ability.get("name")
                    ranks = []
                    for rank in ability.get("ranks", []):
                        spell_id = rank.get("id")
                        level = rank.get("lv")
                        if isinstance(spell_id, int) and isinstance(level, int):
                            ranks.append((spell_id, level))
                    if name and ranks:
                        abilities.append((str(name), ranks))
                families[key] = {
                    "name": str(value.get("n") or value.get("name") or key),
                    "abilities": abilities,
                }
            elif table == "petBeasts":
                family = value.get("fam")
                levels = value.get("lv") or [value.get("minLevel"), value.get("maxLevel")]
                levels = [int(level) for level in levels if isinstance(level, (int, float))]
                if not levels:
                    levels = [1, 1]
                speed = value.get("spd")
                beasts[key] = {
                    "family": int(family) if isinstance(family, (int, float)) else 0,
                    "minLevel": min(levels),
                    "maxLevel": max(levels),
                    "speed": float(speed) if isinstance(speed, (int, float)) else None,
                }
    if not families or not beasts:
        raise SystemExit("No petFamilies/petBeasts records found in %s" % jsonl_path)
    return families, beasts


def build_scout_data(creatures, armor_by_level, families, beasts, data_date):
    npcs = []
    for entry in sorted(creatures):
        row = creatures[entry]
        armor = max(0, int(row.get("Armor") or 0))
        school = int(row.get("SchoolImmuneMask") or 0)
        mechanic = int(row.get("MechanicImmuneMask") or 0)
        resists = [
            int(row.get(name) or 0)
            for name in (
                "ResistanceHoly",
                "ResistanceFire",
                "ResistanceNature",
                "ResistanceFrost",
                "ResistanceShadow",
                "ResistanceArcane",
            )
        ]
        family = int(row.get("Family") or 0)
        if not (armor or school or mechanic or family or any(resists)):
            continue
        npcs.append(
            (
                entry,
                armor,
                school,
                mechanic,
                resists[0],
                resists[1],
                resists[2],
                resists[3],
                resists[4],
                resists[5],
                family,
            )
        )

    lines = [
        "-- Generated by .github/scripts/update_wildinfo_scout_data.py.",
        "-- Sources: cMaNGOS classic-db (GPL-3.0) creature_template stats;",
        "-- Wago.Tools ExpectedStat (game data) armor by level;",
        "-- ForeverDB.net pet data (GPL-3.0 with ForeverDB.net attribution) via",
        "-- FWoW-Research data/foreverdb/Pets.jsonl.",
        "-- Data from ForeverDB.net (https://foreverdb.net). Do not edit by hand.",
        "WildInfoAbilitiesScoutData = {",
        "    dataDate = %s," % lua_string(data_date),
        "    armorByLevel = {%s}," % ",".join(str(value) for value in armor_by_level),
        "    npcs = {",
    ]
    for row in npcs:
        entry = row[0]
        values = ",".join(str(value) for value in row[1:])
        lines.append("        [%d]={%s}," % (entry, values))
    lines.append("    },")
    lines.append("    families = {")
    for family_id in sorted(families):
        family = families[family_id]
        ability_parts = []
        for ability_name, ranks in family["abilities"]:
            rank_parts = ",".join("{%d,%d}" % (spell_id, level) for spell_id, level in ranks)
            ability_parts.append(
                "{n=%s,ranks={%s}}" % (lua_string(ability_name), rank_parts)
            )
        lines.append(
            "        [%d]={n=%s,abilities={%s}},"
            % (family_id, lua_string(family["name"]), ",".join(ability_parts))
        )
    lines.append("    },")
    lines.append("    beasts = {")
    for npc_id in sorted(beasts):
        beast = beasts[npc_id]
        fields = [
            "fam=%d" % beast["family"],
            "minLvl=%d" % beast["minLevel"],
            "maxLvl=%d" % beast["maxLevel"],
        ]
        if beast["speed"] is not None:
            fields.append("spd=%.2f" % beast["speed"])
        lines.append("        [%d]={%s}," % (npc_id, ",".join(fields)))
    lines.append("    },")
    lines.append("}")
    return "\n".join(lines) + "\n", len(npcs)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cmangos-sql", type=Path, required=True)
    parser.add_argument("--expected-stat", type=Path, required=True)
    parser.add_argument("--pets", type=Path, required=True)
    parser.add_argument("--date", default="2026-12-22")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()

    creatures = parse_cmangos_creature_templates(args.cmangos_sql)
    armor_by_level = parse_expected_armor(args.expected_stat)
    families, beasts = parse_pets(args.pets)
    text, npc_count = build_scout_data(
        creatures, armor_by_level, families, beasts, args.date
    )
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(text, encoding="utf-8", newline="\n")
    print("creature_template rows:", len(creatures))
    print("NPC stat rows in scout data:", npc_count)
    print("armor levels:", len([value for value in armor_by_level if value]))
    print("pet families:", len(families), "tameable beasts:", len(beasts))
    print("Wrote", args.out, "(%.1f KB)" % (args.out.stat().st_size / 1024))


if __name__ == "__main__":
    main()
