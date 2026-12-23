#!/usr/bin/env python3
"""Refresh WildInfo's embedded player-ranking data.

Usage:
    python .github/scripts/update_wildinfo_rankings.py --aotc aotcgg-VERSION.zip

The aotc.gg ZIP contains four region data packages (AotcGG_DB_US/EU/KR/TW).
Only those packages and the small Hash.tga rank icon are embedded; the rest of
the addon is not copied. Data is rewritten into WildSpark's namespace so it
loads inside the WildInfo module of the single WildSpark addon folder.

Archon Tooltip ZIPs are checked with --archon, but are not embedded: the
current Archon package and Lua only support retail/classic datasets, not WoW
Forever characters or zones.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Wildspark" / "Modules" / "WildInfo" / "Rankings"
REGIONS = ("US", "EU", "KR", "TW")


def zip_text(zf: zipfile.ZipFile, name: str) -> str:
    return zf.read(name).decode("utf-8-sig").replace("\r\n", "\n")


TOC = ROOT / "Wildspark" / "WildSpark.toc"


def update_aotc_toc_version(version: str) -> None:
    if not TOC.is_file():
        return
    text = TOC.read_text(encoding="utf-8")
    updated, count = re.subn(
        r"^## X-WildInfo-Aotc-Version: .*$",
        f"## X-WildInfo-Aotc-Version: {version}",
        text,
        count=1,
        flags=re.M,
    )
    if count:
        TOC.write_text(updated, encoding="utf-8", newline="")
        print(f"WildSpark.toc: X-WildInfo-Aotc-Version -> {version}")


def fetch_latest_aotc(dest: Path) -> dict:
    """Download the latest aotc.gg CurseForge file through public metadata."""
    request = urllib.request.Request(
        "https://api.cfwidget.com/1845894",
        headers={"User-Agent": "WildSpark aotc.gg updater"},
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        project = json.load(response)
    files = [f for f in project.get("files", []) if f.get("name", "").endswith(".zip")]
    if not files:
        raise SystemExit("No aotc.gg ZIP files reported by CurseForge metadata")
    latest = max(files, key=lambda f: (f.get("uploaded_at", ""), f.get("id", 0)))
    file_id = int(latest["id"])
    name = latest["name"]
    url = f"https://mediafilez.forgecdn.net/files/{file_id // 1000}/{file_id % 1000:03d}/{name}"
    print(f"Latest aotc.gg file: {latest.get('display', name)} ({file_id})")
    request = urllib.request.Request(url, headers={"User-Agent": "WildSpark aotc.gg updater"})
    with urllib.request.urlopen(request, timeout=180) as response:
        dest.write_bytes(response.read())
    return latest


def update_aotc(zip_path: Path) -> None:
    if not zip_path.is_file():
        raise SystemExit(f"AOTC zip not found: {zip_path}")
    OUT.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zip_path) as zf:
        names = zf.namelist()
        toc_name = next((n for n in names if re.search(r"(^|/)AotcGG\.toc$", n)), None)
        toc_version = None
        if toc_name:
            toc = zip_text(zf, toc_name)
            version = re.search(r"^## Version:\s*(.+?)\s*$", toc, re.M)
            if version:
                toc_version = version.group(1)
                print(f"aotc.gg addon version: {toc_version}")

        for region in REGIONS:
            candidates = [
                n
                for n in names
                if re.search(rf"(^|/)AotcGG_DB_{region}/Data\.lua$", n)
            ]
            if not candidates:
                raise SystemExit(f"Missing AotcGG_DB_{region}/Data.lua in {zip_path}")
            text = zip_text(zf, candidates[0])
            fmt = re.search(r"^-- Format (\d+):", text, re.M)
            if fmt and fmt.group(1) != "8":
                raise SystemExit(
                    f"AotcGG_DB_{region} uses data format {fmt.group(1)}; "
                    "this WildSpark build reads format 8."
                )
            lower = region.lower()
            old = (
                "AOTCGG_DATA = AOTCGG_DATA or {}\n"
                f'AOTCGG_DATA["{lower}"] = {{\n'
            )
            if old not in text:
                raise SystemExit(f"Unexpected header in AotcGG_DB_{region}/Data.lua")
            header = (
                "-- Adapted for WildSpark WildInfo from the aotc.gg addon data package.\n"
                "-- Regenerate with .github/scripts/update_wildinfo_rankings.py.\n"
                "local _, addonNS = ...\n"
                "local data = addonNS.WildInfoAotcData or {}\n"
                "addonNS.WildInfoAotcData = data\n"
                f'data["{lower}"] = {{\n'
            )
            transformed = text.replace(old, header, 1)
            if "AOTCGG_DATA" in transformed:
                raise SystemExit(f"Leftover AOTCGG_DATA reference in {region}")
            date = re.search(r'^computedAt = "([^"]+)"', transformed, re.M)
            out = OUT / f"Data_{region}.lua"
            out.write_text(transformed, encoding="utf-8", newline="\n")
            size_mb = out.stat().st_size / (1024 * 1024)
            print(f"  {out.relative_to(ROOT)}: {size_mb:.1f} MB, snapshot {date.group(1) if date else '?'}")

        hash_name = next(
            (n for n in names if re.search(r"(^|/)AotcGG/Hash\.tga$", n)),
            None,
        )
        if hash_name:
            (OUT / "Hash.tga").write_bytes(zf.read(hash_name))
            print("  Wildspark/Modules/WildInfo/Rankings/Hash.tga updated")
        else:
            print("  Warning: AotcGG/Hash.tga not found; existing icon left unchanged")
        if toc_version:
            update_aotc_toc_version(toc_version)


def check_archon(zip_path: Path) -> None:
    if not zip_path.is_file():
        raise SystemExit(f"Archon zip not found: {zip_path}")
    with zipfile.ZipFile(zip_path) as zf:
        names = zf.namelist()
        toc_name = next(
            (n for n in names if re.search(r"(^|/)ArchonTooltipDB_[^/]+\.toc$", n)),
            None,
        )
        if not toc_name:
            raise SystemExit("No ArchonTooltipDB_*.toc found in the Archon zip.")
        toc = zip_text(zf, toc_name)
        game = re.search(r"^## X-Game-Version-ID:\s*(.+?)\s*$", toc, re.M)
        updated = re.search(r"^## X-Updated-At:\s*(.+?)\s*$", toc, re.M)
        key = re.search(r"^## X-Database-Key:\s*(.+?)\s*$", toc, re.M)
        print(
            "Archon package:"
            f" database={key.group(1) if key else '?'},"
            f" game={game.group(1) if game else '?'},"
            f" updated={updated.group(1) if updated else '?'}"
        )
        if game and game.group(1).strip().lower() != "wow-forever":
            raise SystemExit(
                "Archon zip is not a WoW Forever dataset (X-Game-Version-ID is "
                f"{game.group(1)!r}). Archon Tooltip has no WoW Forever tooltip "
                "data support yet, so this zip was not embedded."
            )
        raise SystemExit(
            "This Archon zip reports a WoW Forever dataset, but this WildSpark "
            "build has no Archon Forever runtime integration yet. Nothing was embedded."
        )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--aotc", type=Path, help="aotc.gg addon ZIP")
    parser.add_argument(
        "--aotc-latest",
        action="store_true",
        help="Download the latest aotc.gg ZIP from CurseForge metadata and update",
    )
    parser.add_argument("--archon", type=Path, help="Archon Tooltip addon ZIP (checked only)")
    args = parser.parse_args()
    if not args.aotc and not args.aotc_latest and not args.archon:
        parser.error("give --aotc <zip>, --aotc-latest and/or --archon <zip>")
    if args.aotc_latest:
        with tempfile.TemporaryDirectory() as temp_dir:
            zip_path = Path(temp_dir) / "aotcgg-latest.zip"
            fetch_latest_aotc(zip_path)
            update_aotc(zip_path)
    elif args.aotc:
        update_aotc(args.aotc)
    if args.archon:
        check_archon(args.archon)


if __name__ == "__main__":
    try:
        main()
    except zipfile.BadZipFile as exc:
        raise SystemExit(f"Bad ZIP file: {exc}")
