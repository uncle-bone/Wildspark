#!/usr/bin/env python3
"""Refresh WildGS's embedded level-60 GearScore database.

Reads the aotc.gg addon data package (CurseForge project 1845894) and keeps
only the Gear Score value of every level-60 character in each region (US, EU,
KR, TW), keyed by the top 32 bits of the MurmurHash3 of the aotc.gg character
name slug. No player name is stored: WildGS hashes the name it sees in the
Group Finder or in a unit tooltip and looks up the score in a sorted table.

The output is one Lua file, Wildspark/Modules/WildInfo/WildGS/Scores.lua,
made of base-92 packed strings. Loading it only allocates a few strings, and
one lookup is a binary search (about ten probes) with no table built per
player, so the database is cheap at login and during play.

Every entry holds a block-relative key delta and the Gear Score:
    value = (delta << SHIFT) | score
Blocks of 64 entries start with their absolute 32-bit key, so the reader
binary-searches the block keys, then scans at most 64 entries in that block.

Usage:
    python .github/scripts/update_wildgs_scores.py --aotc-latest
    python .github/scripts/update_wildgs_scores.py --aotc <aotcgg.zip>
    python .github/scripts/update_wildgs_scores.py --aotc <zip> --regions us,eu
"""
from __future__ import annotations

import argparse
import json
import re
import tempfile
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Wildspark" / "Modules" / "WildInfo" / "WildGS" / "Scores.lua"
AOTC_PROJECT = 1845894
BASE = 92
BLOCK = 64
SHIFT = 12  # Gear Score bits per entry (max 4095); delta uses the other bits
REGIONS = ("us", "eu", "kr", "tw")
CLASS_IDS = (1, 2, 3, 4, 5, 7, 8, 9, 11)

# base-92 alphabet: printable ASCII without [ \ ]
ALPHABET = []
DIGIT = {}
for code in range(32, 127):
    if code not in (91, 92, 93):
        DIGIT[chr(code)] = len(ALPHABET)
        ALPHABET.append(chr(code))
assert len(ALPHABET) == BASE


class LuaParser:
    """Small parser for the literal tables in AotcGG_DB_*/Data.lua."""

    def __init__(self, text: str):
        self.s = text
        self.i = 0
        self.n = len(text)

    def ws(self) -> None:
        s, n = self.s, self.n
        while self.i < n:
            c = s[self.i]
            if c in " \t\r\n":
                self.i += 1
            elif c == "-" and self.i + 1 < n and s[self.i + 1] == "-":
                j = s.find("\n", self.i)
                self.i = n if j < 0 else j + 1
            else:
                break

    def peek(self) -> str:
        self.ws()
        return self.s[self.i] if self.i < self.n else ""

    def value(self):
        c = self.peek()
        if c == "{":
            return self.table()
        if c == "[":
            j = self.i + 1
            eq = 0
            while self.s[j] == "=":
                eq += 1
                j += 1
            if self.s[j] != "[":
                raise ValueError(f"unexpected '[' at {self.i}")
            start = j + 1
            close = "]" + "=" * eq + "]"
            end = self.s.index(close, start)
            self.i = end + len(close)
            return self.s[start:end]
        if c in ('"', "'"):
            quote = c
            self.i += 1
            out = []
            escapes = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'"}
            while True:
                c2 = self.s[self.i]
                if c2 == quote:
                    self.i += 1
                    break
                if c2 == "\\":
                    e = self.s[self.i + 1]
                    if e in escapes:
                        out.append(escapes[e])
                        self.i += 2
                    elif e.isdigit():
                        m = re.match(r"\d{1,3}", self.s[self.i + 1 : self.i + 4])
                        out.append(chr(int(m.group(0))))
                        self.i += 1 + len(m.group(0))
                    else:
                        out.append(e)
                        self.i += 2
                else:
                    out.append(c2)
                    self.i += 1
            return "".join(out)
        if c == "-" or c.isdigit():
            m = re.match(r"-?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?", self.s[self.i :])
            txt = m.group(0)
            self.i += len(txt)
            v = float(txt)
            return int(v) if v.is_integer() and "." not in txt and "e" not in txt.lower() else v
        m = re.match(r"[A-Za-z_][A-Za-z0-9_]*", self.s[self.i :])
        if not m:
            raise ValueError(f"unexpected input at {self.i}: {self.s[self.i:self.i+30]!r}")
        ident = m.group(0)
        self.i += len(ident)
        return {"true": True, "false": False, "nil": None}[ident]

    def table(self):
        if self.s[self.i] != "{":
            raise ValueError(f"expected '{{' at {self.i}")
        self.i += 1
        table = {}
        array_index = 0
        while True:
            c = self.peek()
            if c == "}":
                self.i += 1
                return table
            if c == "[" and self.s[self.i : self.i + 2] not in ("[[", "[="):
                self.i += 1
                key = self.value()
                if self.peek() != "]":
                    raise ValueError(f"expected ']' at {self.i}")
                self.i += 1
                if self.peek() != "=":
                    raise ValueError(f"expected '=' at {self.i}")
                self.i += 1
                table[key] = self.value()
            else:
                m = re.match(r"[A-Za-z_][A-Za-z0-9_]*\s*=(?!=)", self.s[self.i :])
                if m and c not in ('"', "'", "["):
                    key = m.group(0).split("=")[0].strip()
                    self.i += len(m.group(0))
                    table[key] = self.value()
                else:
                    array_index += 1
                    table[array_index] = self.value()
            c = self.peek()
            if c in (",", ";"):
                self.i += 1
            elif c != "}":
                raise ValueError(f"expected ',' or '}}' at {self.i}")


def parse_region(path: Path):
    text = path.read_text(encoding="utf-8")
    m = re.search(r'AOTCGG_DATA\["([a-z]+)"\]\s*=\s*', text)
    if not m:
        raise SystemExit(f"AOTCGG_DATA region assignment not found in {path}")
    return m.group(1), LuaParser(text[m.end() :]).value()


def array(table: dict) -> list:
    count = max((k for k in table if isinstance(k, int)), default=0)
    return [None] + [table[i] for i in range(1, count + 1)]


def read_number(data: str, pos: int, digits: int) -> int:
    value = 0
    for i in range(pos, pos + digits):
        value = value * BASE + DIGIT[data[i]]
    return value


def decode_record(table: dict, pos: int) -> list:
    fields = [0]
    count = 0
    for chunk in array(table["chunks"])[1:]:
        width = chunk[1]
        value = read_number(table["data"], pos, width)
        pos += width
        radices = len(chunk) - 1
        if len(fields) < count + radices + 1:
            fields.extend([0] * (count + radices + 1 - len(fields)))
        for f in range(radices, 0, -1):
            value, fields[count + f] = divmod(value, chunk[f + 1])
        count += radices
    return fields


def extract_region(table: dict, snapshot: str):
    if table.get("format") != 8 or table.get("key") != "id" or table.get("base") != BASE:
        raise SystemExit(
            "aotc.gg data format changed (expected format 8, key id, base 92); "
            "update update_wildgs_scores.py and the WildGS reader."
        )
    classes = {}
    total = 0
    max_score = 0
    for key, cls in table["classes"].items():
        if not isinstance(cls, dict) or "index" not in cls:
            continue
        class_id = int(key)
        gs_rows = []
        for t in array(cls["tables"])[1:]:
            has_gs = bool(t["mask"] & 1)
            for row in range(t["n"]):
                if has_gs:
                    fields = decode_record(t, row * t["width"])
                    gs_rows.append(fields[2])
                else:
                    gs_rows.append(0)
        index = cls["index"]
        pairs = []
        for row in range(index["n"]):
            fields = decode_record(index, row * index["width"])
            score = fields[1]
            record_row = fields[2]
            gs = gs_rows[record_row] if 0 <= record_row < len(gs_rows) else 0
            if gs > 0:
                if gs >= (1 << SHIFT):
                    raise SystemExit(f"Gear Score {gs} does not fit in {SHIFT} bits")
                pairs.append((score, gs))
                if gs > max_score:
                    max_score = gs
        pairs.sort()
        # Keep one score per fingerprint if a collision occurs.
        unique = []
        for key_value, gs in pairs:
            if unique and unique[-1][0] == key_value:
                continue
            unique.append((key_value, gs))
        if unique:
            classes[class_id] = unique
            total += len(unique)
    return {
        "computedAt": snapshot,
        "classes": classes,
        "count": total,
        "maxScore": max_score,
    }


def digits_for(max_value: int) -> int:
    width = 1
    capacity = BASE
    while capacity <= max_value:
        width += 1
        capacity *= BASE
    return width


def encode_digits(value: int, width: int) -> str:
    out = []
    for _ in range(width):
        value, d = divmod(value, BASE)
        out.append(ALPHABET[d])
    out.reverse()
    return "".join(out)


def pack_class(pairs: list) -> dict:
    starts = []
    values = []
    max_value = 0
    for start in range(0, len(pairs), BLOCK):
        chunk = pairs[start : start + BLOCK]
        block_start = chunk[0][0]
        starts.append(block_start)
        previous = block_start
        for key, gs in chunk:
            delta = key - previous
            previous = key
            value = (delta << SHIFT) | gs
            values.append(value)
            if value > max_value:
                max_value = value
    width = digits_for(max_value)
    block_width = digits_for(max(starts))
    return {
        "count": len(pairs),
        "blockSize": BLOCK,
        "shift": SHIFT,
        "width": width,
        "blockWidth": block_width,
        "blocks": len(starts),
        "blockData": "".join(encode_digits(v, block_width) for v in starts),
        "data": "".join(encode_digits(v, width) for v in values),
    }


def fetch_latest(dest: Path) -> str:
    project = json.load(
        urllib.request.urlopen(
            urllib.request.Request(
                f"https://api.cfwidget.com/{AOTC_PROJECT}",
                headers={"User-Agent": "WildSpark GearScore DB updater"},
            ),
            timeout=30,
        )
    )
    latest = project.get("download") or {}
    file_id = latest.get("id")
    name = latest.get("name", "")
    if not file_id or not name.endswith(".zip"):
        raise SystemExit("No aotc.gg ZIP file reported by CurseForge metadata")
    url = f"https://mediafilez.forgecdn.net/files/{int(file_id) // 1000}/{int(file_id) % 1000:03d}/{name}"
    print(f"Latest aotc.gg file: {latest.get('display', name)} ({file_id})")
    request = urllib.request.Request(url, headers={"User-Agent": "WildSpark GearScore DB updater"})
    dest.write_bytes(urllib.request.urlopen(request, timeout=120).read())
    return name


def lua_quote(text: str) -> str:
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def write_lua(regions: dict, version: str, source_name: str):
    updated_iso = None
    for data in regions.values():
        updated_iso = data["computedAt"]
        break
    epoch = int(datetime.fromisoformat(updated_iso.replace("Z", "+00:00")).timestamp())
    lines = [
        "-- Generated by .github/scripts/update_wildgs_scores.py. Do not edit.",
        f"-- Source: aotc.gg addon {version} ({source_name}), level-60 characters.",
        f"-- Snapshot: {updated_iso}",
        "-- Stored fields per class: sorted name fingerprints (32-bit MurmurHash3 of",
        "-- the aotc.gg name slug) with a block-relative delta and the Gear Score.",
        "local _, addonNS = ...",
        "addonNS.WildGSData = {",
        f"  updatedAt = {epoch},",
        f"  updatedText = {lua_quote(updated_iso)},",
        f"  sourceVersion = {lua_quote(version)},",
        f"  shift = {SHIFT},",
        "  regions = {",
    ]
    for region in REGIONS:
        if region not in regions:
            continue
        data = regions[region]
        lines.append(f"    {region} = {{")
        lines.append(f"      updatedAt = {epoch},")
        lines.append(f"      computedAt = {lua_quote(data['computedAt'])},")
        lines.append(f"      count = {data['count']},")
        lines.append(f"      maxScore = {data['maxScore']},")
        lines.append("      classes = {")
        for class_id in CLASS_IDS:
            pairs = data["classes"].get(class_id)
            if not pairs:
                continue
            packed = pack_class(pairs)
            lines.append(f"        [{class_id}] = {{")
            lines.append(
                f"          count = {packed['count']}, blockSize = {packed['blockSize']},"
                f" shift = {packed['shift']}, width = {packed['width']},"
                f" blockWidth = {packed['blockWidth']}, blocks = {packed['blocks']},"
            )
            lines.append(f"          blockData = [=[{packed['blockData']}]=],")
            lines.append(f"          data = [=[{packed['data']}]=],")
            lines.append("        },")
        lines.append("      },")
        lines.append("    },")
    lines.extend(["  },", "}", ""])
    OUT.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    total = sum(data["count"] for data in regions.values())
    print(f"Wrote {OUT.relative_to(ROOT)}: {total} players, {OUT.stat().st_size} bytes")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--aotc", type=Path, help="aotc.gg addon ZIP")
    parser.add_argument("--aotc-latest", action="store_true", help="download the latest aotc.gg ZIP")
    parser.add_argument("--regions", default=",".join(REGIONS), help="comma-separated regions (default us,eu,kr,tw)")
    args = parser.parse_args()
    if not args.aotc and not args.aotc_latest:
        parser.error("give --aotc <zip> or --aotc-latest")
    wanted = [r.strip().lower() for r in args.regions.split(",") if r.strip()]
    for region in wanted:
        if region not in REGIONS:
            parser.error(f"unknown region: {region}")

    def run(zip_path: Path, source_name: str):
        with zipfile.ZipFile(zip_path) as zf:
            names = set(zf.namelist())
            toc_candidates = [n for n in names if n.endswith("AotcGG.toc")]
            if not toc_candidates:
                raise SystemExit("AotcGG.toc not found in aotc.gg ZIP")
            toc = zf.read(toc_candidates[0]).decode("utf-8", "replace")
            m = re.search(r"^##\s*Version:\s*(.+)$", toc, re.M)
            version = m.group(1).strip() if m else "unknown"
            regions = {}
            for region in wanted:
                candidates = [n for n in names if n.lower().endswith(f"aotcgg_db_{region}/data.lua")]
                if not candidates:
                    raise SystemExit(f"Missing AotcGG_DB_{region.upper()}/Data.lua in {zip_path}")
                with tempfile.TemporaryDirectory() as tmp:
                    path = Path(tmp) / "Data.lua"
                    path.write_bytes(zf.read(candidates[0]))
                    parsed_region, table = parse_region(path)
                if parsed_region != region:
                    raise SystemExit(f"Expected region {region}, found {parsed_region}")
                print(f"Reading {region.upper()} snapshot {table.get('computedAt')}...")
                data = extract_region(table, table.get("computedAt"))
                print(f"  {data['count']} level-60 players with GearScore, max {data['maxScore']}")
                regions[region] = data
        write_lua(regions, version, source_name)

    if args.aotc:
        run(args.aotc, args.aotc.name)
    else:
        with tempfile.TemporaryDirectory() as tmp:
            zip_path = Path(tmp) / "aotcgg-latest.zip"
            name = fetch_latest(zip_path)
            run(zip_path, name)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
