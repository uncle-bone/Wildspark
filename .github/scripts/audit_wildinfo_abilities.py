#!/usr/bin/env python3
"""Audit WildInfo's dungeon and raid roster against bundled ability sources.

Reads the instance rosters from DungeonWindow.lua and checks each NPC against
the generated runtime databases (foreverdb_overlay.lua, npc_spells.lua and
wowhead_npc_abilities.lua). Optional --json writes the full missing list.
"""

import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ABILITIES = ROOT / "Wildspark" / "Modules" / "WildInfo" / "Abilities"


def parse_dungeon_rosters(path):
    text = path.read_text(encoding="utf-8")
    rosters = {}
    for match in re.finditer(r"local (\w+) = \{\r?\n", text):
        name = match.group(1)
        if name in ("instances", "excludedSpellIDs"):
            continue
        brace = text.index("{", match.start())
        depth = 0
        end = brace
        while end < len(text):
            if text[end] == "{":
                depth += 1
            elif text[end] == "}":
                depth -= 1
                if depth == 0:
                    break
            end += 1
        body = text[brace : end + 1]
        npcs = re.findall(r'\{id = (\d+), name = "([^"]+)"\}', body)
        if npcs and "heading" in body:
            rosters[name] = [(int(npc_id), name_) for npc_id, name_ in npcs]
    instance_block = text[text.index("local instances = {") : text.index("local window")]
    instances = {}
    for match in re.finditer(
        r'\{name = "([^"]+)", levels = "[^"]+", roster = (\w+)\}', instance_block
    ):
        var = match.group(2)
        instances.setdefault(var, []).append(match.group(1))
    return rosters, instances


def parse_overlay(path):
    text = path.read_text(encoding="utf-8")
    npc_start = text.index("    npc = {")
    spell_start = text.index("    spells = {")
    return {
        int(match)
        for match in re.findall(r"^\s*\[(\d+)\] = \{\{", text[npc_start:spell_start], re.M)
    }


def parse_npc_spells(path):
    text = path.read_text(encoding="utf-8")
    return {int(match) for match in re.findall(r"^\[(\d+)\] =", text, re.M)}


def parse_wowhead(path):
    text = path.read_text(encoding="utf-8")
    found = set()
    for npc, body in re.findall(r"addAbilities\((\d+), \{(.*?)\n\}\)", text, re.S):
        if "spellID" in body:
            found.add(int(npc))
    return found


def audit():
    rosters, instances = parse_dungeon_rosters(ABILITIES / "DungeonWindow.lua")
    runtime = ABILITIES / "Database" / "runtime"
    overlay = parse_overlay(runtime / "foreverdb_overlay.lua")
    npc_spells = parse_npc_spells(runtime / "npc_spells.lua")
    wowhead = parse_wowhead(runtime / "wowhead_npc_abilities.lua")
    covered = overlay | npc_spells | wowhead
    names = {}
    instance_of = {}
    for var, npcs in rosters.items():
        for npc_id, name in npcs:
            names[npc_id] = name
            instance_of.setdefault(npc_id, []).extend(instances.get(var, []))
    all_ids = set(names)
    covered_ids = all_ids & covered
    missing_ids = sorted(all_ids - covered)
    missing = [
        {"id": npc_id, "name": names[npc_id], "instances": instance_of.get(npc_id, [])}
        for npc_id in missing_ids
    ]
    return {
        "roster": len(all_ids),
        "covered": len(covered_ids),
        "missing": missing,
        "overlay": len(overlay),
        "npc_spells": len(npc_spells),
        "wowhead": len(wowhead),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", type=Path, help="Write the missing NPC list as JSON")
    args = parser.parse_args()
    result = audit()
    print("Unique dungeon/raid roster NPCs:", result["roster"])
    print("NPCs with bundled abilities:", result["covered"])
    print("NPCs without bundled abilities:", len(result["missing"]))
    print(
        "Source NPC counts: overlay %d, npc_spells %d, wowhead %d"
        % (result["overlay"], result["npc_spells"], result["wowhead"])
    )
    if args.json:
        args.json.write_text(json.dumps(result["missing"], indent=2), encoding="utf-8")
        print("Wrote", args.json)


if __name__ == "__main__":
    main()
