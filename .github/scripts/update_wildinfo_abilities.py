#!/usr/bin/env python3
"""Build WildInfo's NPC ability overlay from ForeverDB and NpcAbilities data.

The overlay is written to
Wildspark/Modules/WildInfo/Abilities/Database/runtime/foreverdb_overlay.lua.

Inputs are JSON dumps made by the two Lua helpers in this folder:
  foreverdb_to_json.lua   - ForeverDB_Full spell and nspell tables
  forevernpc_to_json.lua  - base ForeverNPCAbilities data tables
The optional NpcAbilities addon folder supplies extra NPC/spell links. Only
links whose spell ID and name both match the ForeverDB client spell table are
kept.
"""

import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUT = ROOT / "Wildspark" / "Modules" / "WildInfo" / "Abilities" / "Database" / "runtime" / "foreverdb_overlay.lua"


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


def clean_description(text):
    if not text:
        return None
    text = str(text).replace("\\n", " ").replace("\r", " ").replace("\n", " ").replace("\t", " ")
    text = re.sub(r"\$l([^:;]+):([^;]+);", lambda m: m.group(1), text)
    text = re.sub(r"\$g([^:;]+):([^;]+);", lambda m: m.group(1), text)
    text = re.sub(r"\$\?s\d+\[[^\]]*\]\[[^\]]*\]", "", text)
    text = re.sub(r"\$\{[^{}]*\}", "", text)
    text = re.sub(r"\$<[^>]*>", "", text)
    text = re.sub(r"\$\([^)]*\)", "", text)
    text = re.sub(r"\$[A-Za-z0-9*/;.,_-]+", "X", text)
    text = re.sub(r"\s+([.,;:])", r"\1", text)
    text = re.sub(r"\s+", " ", text).strip()
    return text or None


def parse_npcabilities(folder):
    npc_dir = folder / "Database" / "Npcs"
    npc = {}
    for name in ("npcsOne.lua", "npcsTwo.lua", "npcsThree.lua", "npcsFour.lua", "npcsFive.lua"):
        path = npc_dir / name
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        for match in re.finditer(r"_G\['NpcAbilitiesNpcData'\]\[(\d+)\]\s*=\s*\{spell_ids\s*=\s*\{([^}]*)\}", text):
            npc[int(match.group(1))] = [int(x) for x in re.findall(r"\d+", match.group(2))]
    names = {}
    ability_path = folder / "Database" / "Abilities" / "enUS.lua"
    if ability_path.exists():
        text = ability_path.read_text(encoding="utf-8", errors="replace")
        for line in text.splitlines():
            match = re.match(r'\[(\d+)\] = \{name = "', line)
            if not match:
                continue
            spell_id = int(match.group(1))
            raw = []
            i = match.end()
            while i < len(line):
                ch = line[i]
                if ch == "\\":
                    raw.append(line[i:i + 2])
                    i += 2
                    continue
                if ch == '"':
                    break
                raw.append(ch)
                i += 1
            value = "".join(raw)
            value = value.replace('\\"', '"').replace("\\\\", "\\")
            names[spell_id] = value
    return npc, names


def build_overlay(foreverdb, forevernpc, npcabilities):
    spells = {int(k): v for k, v in foreverdb.get("spell", {}).items()}
    nspell = {
        int(npc): {int(spell): info for spell, info in records.items()}
        for npc, records in foreverdb.get("nspell", {}).items()
    }
    base_npc = {int(k) for k in forevernpc.get("npcData", {})} | {int(k) for k in forevernpc.get("abilities", {})}

    base_spells = {}
    for npc, record in forevernpc.get("npcData", {}).items():
        base_spells.setdefault(int(npc), set()).update(int(x) for x in record.get("classic_spell_ids", []))
    for npc, rows in forevernpc.get("abilities", {}).items():
        for row in rows:
            if isinstance(row, dict) and row.get("spellID"):
                base_spells.setdefault(int(npc), set()).add(int(row["spellID"]))
    for npc, rows in nspell.items():
        base_spells.setdefault(npc, set()).update(rows)

    npcabilities_npc, npcabilities_names = npcabilities if npcabilities else ({}, {})
    overlay_npc = {}

    for npc, rows in nspell.items():
        entries = []
        for spell_id in sorted(rows):
            info = rows[spell_id] or []
            when = info[0] if len(info) > 0 else nil_or_empty()
            min_repeat = int(info[1]) if len(info) > 1 and isinstance(info[1], (int, float)) else 0
            max_repeat = int(info[2]) if len(info) > 2 and isinstance(info[2], (int, float)) else 0
            entries.append((spell_id, when, min_repeat, max_repeat))
        overlay_npc[npc] = entries

    added_npc = 0
    added_links = 0
    for npc, spell_ids in npcabilities_npc.items():
        if not spell_ids:
            continue
        known = base_spells.get(npc, set())
        validated = [
            sid for sid in spell_ids
            if sid in spells
            and npcabilities_names.get(sid, "").strip().lower() == str(spells[sid].get("n", "")).strip().lower()
        ]
        if not validated:
            continue
        if npc in base_npc or npc in nspell:
            fresh = [sid for sid in validated if sid not in known]
            if not fresh:
                continue
        else:
            # A new NPC only ships when every listed spell matches ForeverDB.
            if len(validated) != len(spell_ids):
                continue
            fresh = validated
            added_npc += 1
        entries = overlay_npc.setdefault(npc, [])
        existing = {entry[0] for entry in entries}
        for spell_id in fresh:
            if spell_id in existing:
                continue
            entries.append((spell_id, "", 0, 0))
            existing.add(spell_id)
            added_links += 1

    used_spells = {entry[0] for entries in overlay_npc.values() for entry in entries}
    for spell_ids in base_spells.values():
        for spell_id in spell_ids:
            if spell_id in spells:
                used_spells.add(spell_id)
    used_spells = sorted(used_spells)
    overlay_spells = {}
    for spell_id in used_spells:
        spell = spells.get(spell_id)
        if not spell:
            continue
        record = {}
        if spell.get("n"):
            record["n"] = spell["n"]
        description = clean_description(spell.get("d"))
        if description:
            record["d"] = description
        for key in ("cast", "cd", "ccd", "cost", "ptype", "school"):
            if isinstance(spell.get(key), (int, float)) and spell[key] != 0:
                record[key] = int(spell[key])
        rng = spell.get("rng")
        if isinstance(rng, list) and len(rng) >= 2 and (rng[0] or rng[1]):
            record["rng"] = [int(rng[0] or 0), int(rng[1] or 0)]
        if "cost" in record and "ptype" not in record:
            record["ptype"] = 0
        overlay_spells[spell_id] = record

    return overlay_npc, overlay_spells, added_npc, added_links


def nil_or_empty():
    return ""


def write_overlay(path, overlay_npc, overlay_spells, meta):
    lines = [
        "-- Generated by .github/scripts/update_wildinfo_abilities.py.",
        "-- Sources: ForeverDB.net build 1.60.1.71542 (GPL-3.0), ForeverNPCAbilities 1.10.1,",
        "-- and NpcAbilities 1.2.1 links validated against the ForeverDB client spell table.",
        "-- Do not edit by hand.",
        "WildInfoAbilitiesOverlay = {",
        "    dataDate = %s," % lua_string(meta.get("dataDate", "unknown")),
        "    npc = {",
    ]
    for npc in sorted(overlay_npc):
        parts = []
        for entry in overlay_npc[npc]:
            spell_id, when, min_repeat, max_repeat = entry
            if when:
                parts.append("{%d,%s,%d,%d}" % (spell_id, lua_string(when), min_repeat, max_repeat))
            else:
                parts.append("{%d}" % spell_id)
        lines.append("        [%d] = {%s}," % (npc, ",".join(parts)))
    lines.append("    },")
    lines.append("    spells = {")
    for spell_id in sorted(overlay_spells):
        record = overlay_spells[spell_id]
        fields = []
        if "n" in record:
            fields.append("n=%s" % lua_string(record["n"]))
        if "d" in record:
            fields.append("d=%s" % lua_string(record["d"]))
        for key in ("cast", "cd", "ccd", "cost", "ptype", "school"):
            if key in record:
                fields.append("%s=%d" % (key, record[key]))
        if "rng" in record:
            fields.append("rng={%d,%d}" % (record["rng"][0], record["rng"][1]))
        lines.append("        [%d] = {%s}," % (spell_id, ",".join(fields)))
    lines.append("    },")
    lines.append("}")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--foreverdb-json", required=True)
    parser.add_argument("--forevernpc-json", required=True)
    parser.add_argument("--npcabilities", default=str(ROOT / "NpcAbilities" / "NpcAbilities"))
    parser.add_argument("--out", default=str(DEFAULT_OUT))
    args = parser.parse_args()

    foreverdb = json.load(open(args.foreverdb_json, encoding="utf-8"))
    forevernpc = json.load(open(args.forevernpc_json, encoding="utf-8"))
    npcabilities_folder = Path(args.npcabilities)
    npcabilities = parse_npcabilities(npcabilities_folder) if npcabilities_folder.exists() else ({}, {})

    overlay_npc, overlay_spells, added_npc, added_links = build_overlay(foreverdb, forevernpc, npcabilities)
    meta = {"dataDate": str(foreverdb.get("meta", {}).get("build", "unknown"))}
    write_overlay(Path(args.out), overlay_npc, overlay_spells, meta)
    print("NPCs with overlay abilities:", len(overlay_npc))
    print("Spells in overlay metadata:", len(overlay_spells))
    print("NpcAbilities validated new NPCs:", added_npc, "links:", added_links)
    print("Wrote", args.out)


if __name__ == "__main__":
    main()
