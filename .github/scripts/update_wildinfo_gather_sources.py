#!/usr/bin/env python3
"""Generate WildInfo's WhereToGather item tooltip data from WhereToGather Forever.

Usage:
    python update_wildinfo_gather_sources.py <WhereToGatherForever.zip or folder>

The output is Wildspark/Modules/WildInfo/WhereToGatherData.lua. The parser reads
the six Forever data files and keeps the first entry for each item ID, which is
the entry the addon itself would return. Upstream errors and database updates
are applied in OVERRIDES below.
"""
from __future__ import annotations

import argparse
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUTPUT = ROOT / "Wildspark" / "Modules" / "WildInfo" / "WhereToGatherData.lua"

# Same category order as WhereToGatherForever/WhereToGather.lua.
FILES = (
    "WhereToGatherHerbs.lua",
    "WhereToGatherMetals.lua",
    "WhereToGatherLeather.lua",
    "WhereToGatherEnchanting.lua",
    "WhereToGatherCloth.lua",
    "WhereToGatherElemental.lua",
)

# Corrections and updates to the Forever 1.0 source:
# - Elementium Ingot is item 18562; the upstream file repeats 3858 (Mithril Ore),
#   so its Elementium Ingot branch is unreachable. Restore the item ID and the
#   drop text used by the retail addon.
# - Bronze Bar is smelted from Copper Bar + Tin Bar, not "1Bronze Bar".
# - Enchanted Thorium Bar (12655) uses 3 Dream Dust (11176), not Rich Illusion
#   Dust; CMaNGOS spell 17180 and the Forever client reagent data agree.
# - Zone lists refreshed on 2026-12-22 from QuestieDB Forever 1.1.16 object
#   spawn counts (top four named zones).
# - Added four Forever mining materials missing from WhereToGather Forever 1.0:
#   Fel Crystal (248819) and Torbernite (248820) from Heavy Thorium Veins in
#   Mount Hyjal, Bauxite (249425) from Gold Veins and Mithril Deposits, and
#   Pitchblende (249426) from thorium, truesilver and dark iron nodes.
OVERRIDES = {
    785: "Gathered in:\nThe Barrens\nAshenvale\nDarkshore\nWestfall",
    2449: "Gathered in:\nThe Barrens\nDurotar\nTirisfal Glades\nDun Morogh",
    2450: "Gathered in:\nThe Barrens\nDuskwood\nAshenvale\nWestfall",
    2453: "Gathered in:\nStonetalon Mountains\nThe Barrens\nHillsbrad Foothills\nWetlands",
    2770: "Gathered in:\nDurotar\nWestfall\nMulgore\nElwynn Forest",
    2771: "Gathered in:\nArathi Highlands\nStranglethorn Vale\nWestfall\nWetlands",
    2772: "Gathered in:\nArathi Highlands\nStranglethorn Vale\nAlterac Mountains\nBadlands",
    2775: "Gathered in:\nArathi Highlands\nStranglethorn Vale\nWestfall\nAlterac Mountains",
    2776: "Gathered in:\nArathi Highlands\nBurning Steppes\nStranglethorn Vale\nAlterac Mountains",
    3355: "Gathered in:\nArathi Highlands\nStonetalon Mountains\nStranglethorn Vale\nWetlands",
    3356: "Gathered in:\nStranglethorn Vale\nWetlands\nAshenvale\nThe Barrens",
    3357: "Gathered in:\nStranglethorn Vale\nWetlands\nArathi Highlands\nAlterac Mountains",
    3358: "Gathered in:\nStranglethorn Vale\nArathi Highlands\nSwamp of Sorrows\nAlterac Mountains",
    3369: "Gathered in:\nDuskwood\nDesolace\nWetlands\nArathi Highlands",
    3818: "Gathered in:\nArathi Highlands\nSwamp of Sorrows\nAlterac Mountains\nStranglethorn Vale",
    3820: "Gathered in:\nStranglethorn Vale\nWetlands\nAshenvale\nThe Barrens",
    3821: "Gathered in:\nStranglethorn Vale\nArathi Highlands\nSwamp of Sorrows\nAlterac Mountains",
    3858: "Gathered in:\nArathi Highlands\nBurning Steppes\nStranglethorn Vale\nBadlands",
    4625: "Gathered in:\nTanaris\nSearing Gorge\nBlasted Lands\nBadlands",
    7911: "Gathered in:\nArathi Highlands\nBurning Steppes\nBadlands\nBlasted Lands",
    8831: "Gathered in:\nAzshara\nThe Hinterlands\nTanaris\nFeralas",
    8836: "Gathered in:\nWestern Plaguelands\nEastern Plaguelands\nFelwood",
    8838: "Gathered in:\nThe Hinterlands\nAzshara\nFeralas\nEastern Plaguelands",
    8839: "Gathered in:\nSwamp of Sorrows\nUn'Goro Crater",
    8845: "Gathered in:\nThe Hinterlands\nDesolace\nMaraudon",
    10620: "Gathered in:\nBurning Steppes\nEastern Plaguelands\nBlasted Lands\nThe Hinterlands",
    13463: "Gathered in:\nAzshara\nEastern Plaguelands\nUn'Goro Crater\nFelwood",
    13464: "Gathered in:\nUn'Goro Crater\nAzshara\nEastern Plaguelands\nFelwood",
    13465: "Gathered in:\nWinterspring\nUn'Goro Crater\nAzshara\nBurning Steppes",
    13466: "Gathered in:\nEastern Plaguelands\nFelwood\nWestern Plaguelands",
    13468: "Gathered in:\nSilithus\nBurning Steppes\nWinterspring\nEastern Plaguelands",
    18562: "Dropped from Blackwing Technicians and\nMaster Elemental Shaper Krixix\nin Blackwing Lair",
    2841: "Smelted by Miners using:\n1 Copper Bar\n1 Tin Bar",
    12655: "Created by Enchanters using:\n1 Thorium Bar\n3 Dream Dust",
    248819: "Dropped from Heavy Thorium Veins\nin Mount Hyjal.",
    248820: "Dropped from Heavy Thorium Veins\nin Mount Hyjal.",
    249425: "Dropped from Gold Veins and\nMithril Deposits.",
    249426: "Dropped from Small and Rich Thorium Veins,\nTruesilver Deposits, Dark Iron Deposits,\nand Heavy Thorium Veins.",
}

ID_RE = re.compile(r'itemId\s*==\s*"(\d+)"')
STRING_RE = re.compile(r'(?:return|[A-Za-z_][A-Za-z0-9_]*\s*=)\s*"((?:\\.|[^"\\])*)"')


def decode_lua_string(value: str) -> str:
    out = []
    i = 0
    while i < len(value):
        char = value[i]
        if char == "\\" and i + 1 < len(value):
            nxt = value[i + 1]
            if nxt == "n":
                out.append("\n")
            elif nxt == "r":
                out.append("\r")
            elif nxt == "t":
                out.append("\t")
            elif nxt in ('"', "'", "\\"):
                out.append(nxt)
            else:
                out.append(nxt)
            i += 2
            continue
        out.append(char)
        i += 1
    return "".join(out)


def lua_quote(value: str) -> str:
    value = value.replace("\\", "\\\\").replace('"', '\\"')
    value = value.replace("\r", "\\r").replace("\n", "\\n").replace("\t", "\\t")
    return '"' + value + '"'


def read_sources(source: Path) -> dict[str, str]:
    texts: dict[str, str] = {}
    if source.is_file():
        with zipfile.ZipFile(source) as archive:
            for name in archive.namelist():
                base = Path(name).name
                if base in FILES and base not in texts:
                    texts[base] = archive.read(name).decode("utf-8-sig")
    elif source.is_dir():
        base_dir = source
        if not any((base_dir / name).exists() for name in FILES):
            child = base_dir / "WhereToGatherForever"
            if child.is_dir():
                base_dir = child
        for name in FILES:
            path = base_dir / name
            if path.is_file():
                texts[name] = path.read_text(encoding="utf-8-sig")
    else:
        raise SystemExit(f"Source not found: {source}")
    missing = [name for name in FILES if name not in texts]
    if missing:
        raise SystemExit("Missing WhereToGather Forever data files: " + ", ".join(missing))
    return texts


def parse_items(texts: dict[str, str]) -> dict[int, str]:
    items: dict[int, str] = {}
    for filename in FILES:
        text = texts[filename]
        matches = list(ID_RE.finditer(text))
        for index, match in enumerate(matches):
            end = matches[index + 1].start() if index + 1 < len(matches) else len(text)
            block = text[match.end():end]
            string_match = STRING_RE.search(block)
            if not string_match:
                continue
            item_id = int(match.group(1))
            if item_id in items:
                continue  # first matching branch wins, as in the addon's if/elseif chain
            items[item_id] = decode_lua_string(string_match.group(1))
    for item_id, text in OVERRIDES.items():
        items[item_id] = text
    return items


def render(items: dict[int, str]) -> str:
    lines = [
        "-- Generated by .github/scripts/update_wildinfo_gather_sources.py from",
        "-- WhereToGather Forever 1.0 (WhereToGatherForever.zip, CurseForge file 9757310,",
        "-- 2026-11-22) by Spiolex (Jack Thallon). Do not edit by hand.",
        "-- Updated 2026-12-22 from QuestieDB Forever 1.1.16 object spawn/drop data",
        "-- and Everloot: zone lists refreshed; Fel Crystal, Torbernite, Bauxite and",
        "-- Pitchblende added.",
        "-- Corrected: Elementium Ingot (18562) restored from the duplicate 3858 branch;",
        "-- Bronze Bar (2841) and Enchanted Thorium Bar (12655) recipes fixed.",
        "local _, addonNS = ...",
        "local ns = addonNS.WildInfoCore or {}",
        "addonNS.WildInfoCore = ns",
        "",
        'ns.GatherSourcesVersion = { source = "WhereToGather Forever", version = "1.0", date = "2026-11-22", updated = "2026-12-22" }',
        "",
        "-- [itemID] = tooltip text",
        "ns.GatherSources = {",
    ]
    for item_id in sorted(items):
        lines.append(f"    [{item_id}] = {lua_quote(items[item_id])},")
    lines.extend(["}", ""])
    return "\n".join(lines)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="WhereToGatherForever.zip or extracted folder")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    items = parse_items(read_sources(args.source))
    args.output.write_text(render(items), encoding="utf-8", newline="\n")
    print(f"Wrote {args.output} with {len(items)} item entries.")


if __name__ == "__main__":
    main()
