#!/usr/bin/env python3
"""Refresh WildInfo's embedded Warcraft Logs WoW Forever database.

The public Warcraft Logs v2 API serves Forever zones 3001 (Onyxia's Lair),
3002 (Hyjal Summit) and 3003 (Barrow Deeps). This script scans all 20 pages
of every Forever encounter leaderboard, keeps only US PvE (server region US,
server "Normal") characters, and writes a compact embedded Lua package for
WildInfo tooltips.

US PvE ranks and parses need the global leaderboard order and the total
ranked parses for each class/spec. The totals come from report rankings of
a few public Forever reports, cached alongside the leaderboard pages.

Credentials are read from WCL_CLIENT_ID and WCL_CLIENT_SECRET, or from a
two-line file given with --credentials-file. Never commit credentials.

Warcraft Logs limits one developer account to an hourly point budget that is
shared by application and database points. A full scan cannot fit in one
hour, so the hourly GitHub workflow uses --rotate. Each --rotate run spends a
bounded part of the hourly budget on up to a few overall boss leaderboards
and a few class/spec slice leaderboards. Rotation state and the collected
rows are kept in tracked JSON files next to the script, so coverage builds
up over runs and the class/spec slices cycle back to the start. Use
--init-state once to seed the state from cached pages and reports, and
--from-state to rebuild the Lua package without API calls. The older full
scan modes (--fresh, --allow-partial, --wait, --offline) remain available.
"""
from __future__ import annotations

import argparse
import base64
import json
import os
import re
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Wildspark" / "Modules" / "WildInfo" / "Rankings" / "WclData_US.lua"
MANUAL = ROOT / ".github" / "scripts" / "wcl_manual_us.json"
STATE_DIR = ROOT / ".github" / "scripts"
TOKEN_URL = "https://www.warcraftlogs.com/oauth/token"
API_URL = "https://www.warcraftlogs.com/api/v2/client"

# Hourly rotation limits. Each ranking page costs about 1 database point and
# 2 application points; 3 overall boss jobs plus slice jobs stay inside the
# 250 database and 1000 application points per hour limits with headroom.
BOSSES_PER_RUN = 3
MAX_SLICE_JOBS = 10
PAGE_RESERVE_DB = 15
PAGE_RESERVE_APP = 30

# Forever zones and encounters, in the order Warcraft Logs returns them.
ZONES = [
    (3001, "Onyxia's Lair"),
    (3002, "Hyjal Summit"),
    (3003, "Barrow Deeps"),
]
ENCOUNTERS = [
    (251084, 3001, "Onyxia"),
    (3337, 3002, "Bandalar, Summit Guardian"),
    (3338, 3002, "Old Gloomlurker"),
    (3339, 3002, "Time-Lost Battalion"),
    (3340, 3002, "Sylvestris Dusksong"),
    (3341, 3002, "Anara Chillwind"),
    (3342, 3002, "Elder Minderel"),
    (3343, 3002, "Tracker Stillwind"),
    (3344, 3002, "Ancient of Decay"),
    (3345, 3002, "Gharalis the Abyssal"),
    (3346, 3002, "Kathris the Haunted"),
    (3347, 3002, "Council of Thorns"),
    (3348, 3002, "Nythus the Dreambound"),
    (3349, 3002, "The Wild King"),
    (3483, 3003, "Well of Sorrow"),
    (3484, 3003, "Amethrax"),
    (3485, 3003, "Ravus and Darlissa"),
    (3486, 3003, "Elder Tangleclaw"),
    (3487, 3003, "Del'lynar Songwood"),
    (3488, 3003, "Umbrinoth"),
    (3489, 3003, "Khalith the Dreadspinner"),
    (3490, 3003, "Sonya Darkhallow"),
    (3491, 3003, "Chillhowl"),
]
CLASS_IDS = {
    "Warrior": 1,
    "Paladin": 2,
    "Hunter": 3,
    "Rogue": 4,
    "Priest": 5,
    "Shaman": 7,
    "Mage": 8,
    "Warlock": 9,
    "Druid": 11,
}
MAX_PAGE = 20

# Class/spec leaderboards rotated by --rotate. Each slice has its own top
# 2,000 per boss (20 pages of 100). Every pair below appeared in Warcraft Logs
# Forever report rankings; the API caps each slice at page 20.
SLICES = [
    ("Druid", "Balance"),
    ("Druid", "Feral"),
    ("Druid", "Guardian"),
    ("Druid", "Restoration"),
    ("Hunter", "BeastMastery"),
    ("Hunter", "Marksmanship"),
    ("Hunter", "Survival"),
    ("Mage", "Arcane"),
    ("Mage", "Fire"),
    ("Mage", "Frost"),
    ("Paladin", "Holy"),
    ("Paladin", "Protection"),
    ("Paladin", "Retribution"),
    ("Priest", "Discipline"),
    ("Priest", "Holy"),
    ("Priest", "Shadow"),
    ("Rogue", "Assassination"),
    ("Rogue", "Combat"),
    ("Rogue", "Subtlety"),
    ("Shaman", "Elemental"),
    ("Shaman", "Enhancement"),
    ("Shaman", "Restoration"),
    ("Warlock", "Affliction"),
    ("Warlock", "Demonology"),
    ("Warlock", "Destruction"),
    ("Warrior", "Arms"),
    ("Warrior", "Fury"),
    ("Warrior", "Protection"),
]


class BudgetStop(Exception):
    pass


def log(message: str) -> None:
    print(message, flush=True)


class WclClient:
    def __init__(self, client_id: str, client_secret: str, cache: Path, wait: bool):
        self.client_id = client_id
        self.client_secret = client_secret
        self.cache = cache
        self.wait = wait
        self.token = self._load_token()

    def _load_token(self) -> str:
        token_file = self.cache / "token.json"
        now = time.time()
        if token_file.is_file():
            try:
                saved = json.loads(token_file.read_text(encoding="utf-8"))
                if saved.get("access_token") and saved.get("expires_at", 0) > now + 300:
                    return saved["access_token"]
            except (OSError, ValueError):
                pass
        body = urllib.parse.urlencode({"grant_type": "client_credentials"}).encode()
        auth = base64.b64encode(f"{self.client_id}:{self.client_secret}".encode()).decode()
        request = urllib.request.Request(
            TOKEN_URL,
            data=body,
            headers={
                "Authorization": "Basic " + auth,
                "Content-Type": "application/x-www-form-urlencoded",
            },
        )
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                data = json.loads(response.read().decode())
        except urllib.error.HTTPError as exc:
            raise SystemExit(
                f"Warcraft Logs token request failed ({exc.code}). "
                "Check WCL_CLIENT_ID and WCL_CLIENT_SECRET."
            )
        self.cache.mkdir(parents=True, exist_ok=True)
        token_file.write_text(
            json.dumps(
                {
                    "access_token": data["access_token"],
                    "expires_at": now + int(data.get("expires_in", 3600)),
                }
            ),
            encoding="utf-8",
        )
        return data["access_token"]

    def graphql(self, query: str, variables: dict | None = None) -> dict:
        body = json.dumps({"query": query, "variables": variables or {}}).encode()
        request = urllib.request.Request(
            API_URL,
            data=body,
            headers={
                "Authorization": "Bearer " + self.token,
                "Content-Type": "application/json",
            },
        )
        for attempt in range(3):
            try:
                with urllib.request.urlopen(request, timeout=90) as response:
                    return json.loads(response.read().decode())
            except urllib.error.HTTPError as exc:
                if exc.code == 401:
                    raise SystemExit("Warcraft Logs refused the API token (HTTP 401).")
                if attempt == 2:
                    return {"http_error": exc.code, "body": exc.read().decode()[:500]}
            except (urllib.error.URLError, TimeoutError, OSError) as exc:
                if attempt == 2:
                    return {"error": str(exc)}
                time.sleep(5)
        return {}

    def rate_limit(self) -> dict:
        response = self.graphql(
            "{ rateLimitData { limitPerHour pointsSpentThisHour pointsResetIn "
            "databaseLimitPerHour databasePointsSpentThisHour } }"
        )
        return (response.get("data") or {}).get("rateLimitData") or {}

    def ensure_budget(self) -> None:
        while True:
            limits = self.rate_limit()
            if not limits:
                time.sleep(15)
                continue
            app_limit = limits.get("limitPerHour") or 1000
            db_limit = limits.get("databaseLimitPerHour") or 250
            app_spent = limits.get("pointsSpentThisHour") or 0
            db_spent = limits.get("databasePointsSpentThisHour") or 0
            if db_spent < db_limit - 4 and app_spent < app_limit - 8:
                return
            reset = int(limits.get("pointsResetIn") or 60)
            if not self.wait:
                raise BudgetStop(
                    f"Warcraft Logs budget reached (database {db_spent:.1f}/{db_limit}, "
                    f"application {app_spent:.1f}/{app_limit}, resets in {reset}s). "
                    "Run again with --wait or after the reset."
                )
            delay = max(30, min(900, reset + 12))
            log(
                f"Warcraft Logs budget reached (database {db_spent:.1f}/{db_limit}, "
                f"application {app_spent:.1f}/{app_limit}); waiting {delay}s"
            )
            time.sleep(delay)


def get_credentials(args) -> tuple[str, str]:
    client_id = (args.client_id or "").strip()
    client_secret = (args.client_secret or "").strip()
    if (not client_id or not client_secret) and args.credentials_file:
        lines = [
            line.strip()
            for line in Path(args.credentials_file).read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]
        if len(lines) >= 2:
            client_id, client_secret = lines[0], lines[1]
    if not client_id or not client_secret:
        raise SystemExit(
            "Set WCL_CLIENT_ID and WCL_CLIENT_SECRET, or give --credentials-file "
            "with the client id on line 1 and the client secret on line 2."
        )
    return client_id, client_secret


def crawl_pages(client: WclClient | None, cache: Path, fresh: bool = False) -> dict[int, list[dict]]:
    """Fetch and cache all leaderboard pages for every Forever encounter."""
    pages_dir = cache / "pages"
    pages_dir.mkdir(parents=True, exist_ok=True)
    query = (
        "query($e:Int!,$p:Int!){ worldData { encounter(id:$e) { id name "
        "characterRankings(page:$p) } } }"
    )
    result: dict[int, list[dict]] = {}
    for encounter_id, _zone_id, _name in ENCOUNTERS:
        rows: list[dict] = []
        for page in range(1, MAX_PAGE + 1):
            page_file = pages_dir / f"{encounter_id}_{page}.json"
            end_file = pages_dir / f"{encounter_id}_end.json"
            if not fresh and page_file.is_file():
                saved = json.loads(page_file.read_text(encoding="utf-8"))
                page_rows = saved.get("rankings") or []
                rows.extend(page_rows)
                if not page_rows or not saved.get("hasMore"):
                    break
                continue
            if not fresh and end_file.is_file():
                break
            if client is None:
                raise SystemExit(
                    f"Offline mode: missing cached page {page_file.name}. Run without --offline first."
                )
            client.ensure_budget()
            response = client.graphql(query, {"e": encounter_id, "p": page})
            if any(k in response for k in ("errors", "http_error", "error")):
                end_file.write_text(
                    json.dumps({"stopped_at_page": page, "response": response})[:1000],
                    encoding="utf-8",
                )
                break
            payload = (response.get("data") or {}).get("worldData", {}).get("encounter")
            rankings = payload.get("characterRankings") if payload else None
            if not rankings:
                end_file.write_text(
                    json.dumps({"stopped_at_page": page, "reason": "no rankings"})[:1000],
                    encoding="utf-8",
                )
                break
            page_rows = rankings.get("rankings") or []
            has_more = bool(rankings.get("hasMorePages"))
            page_file.write_text(
                json.dumps(
                    {
                        "page": page,
                        "hasMore": has_more,
                        "count": rankings.get("count"),
                        "rankings": page_rows,
                    },
                    ensure_ascii=False,
                ),
                encoding="utf-8",
            )
            rows.extend(page_rows)
            log(f"  {encounter_id} page {page}: {len(page_rows)} rows")
            if not page_rows or not has_more:
                break
            time.sleep(0.15)
        result[encounter_id] = rows
    return result


def is_us_pve(row: dict) -> bool:
    server = row.get("server") or {}
    return server.get("region") == "US" and server.get("name") == "Normal"


def parse_report_rankings(payload) -> dict[tuple[int, str, str], int]:
    """Extract totalParses per (encounter, class, spec) from a report rankings JSON."""
    totals: dict[tuple[int, str, str], int] = {}
    if isinstance(payload, str):
        try:
            payload = json.loads(payload)
        except ValueError:
            return totals
    fights = payload.get("data") if isinstance(payload, dict) else None
    if isinstance(fights, dict):
        fights = fights.get("data")
    if not isinstance(fights, list):
        return totals
    for fight in fights:
        if not isinstance(fight, dict):
            continue
        encounter = fight.get("encounter") or {}
        encounter_id = encounter.get("id")
        if not isinstance(encounter_id, int):
            continue
        roles = fight.get("roles") or {}
        for role in roles.values():
            characters = role.get("characters") if isinstance(role, dict) else None
            for character in characters or []:
                class_name = character.get("class")
                spec_name = character.get("spec")
                total = character.get("totalParses")
                if class_name in CLASS_IDS and spec_name and isinstance(total, int) and total > 0:
                    totals[(encounter_id, class_name, spec_name)] = total
    return totals


def gather_totals(
    client: WclClient | None,
    cache: Path,
    rankings: dict[int, list[dict]],
    fresh: bool = False,
) -> dict[tuple[int, str, str], int]:
    """Fetch a small set of reports to cover total ranked parses per spec."""
    reports_dir = cache / "reports"
    reports_dir.mkdir(parents=True, exist_ok=True)
    totals: dict[tuple[int, str, str], int] = {}
    cached_rankings: dict[str, dict] = {}
    if not fresh:
        for report_file in sorted(reports_dir.glob("*.json")):
            try:
                response = json.loads(report_file.read_text(encoding="utf-8"))
            except (OSError, ValueError):
                continue
            report = (response.get("data") or {}).get("reportData", {}).get("report") if isinstance(response, dict) else None
            if isinstance(report, dict):
                cached_rankings[report_file.stem] = report.get("rankings")
                totals.update(parse_report_rankings(report.get("rankings")))
    if cached_rankings:
        log(f"  {len(cached_rankings)} cached reports cover {len(totals)} spec totals")

    needed: set[tuple[int, str, str]] = set()
    report_refs: dict[str, set[tuple[int, str, str]]] = {}
    report_weight: dict[str, int] = {}
    for encounter_id, rows in rankings.items():
        for row in rows:
            if not is_us_pve(row):
                continue
            class_name = row.get("class")
            spec_name = row.get("spec")
            if class_name not in CLASS_IDS or not spec_name:
                continue
            pair = (encounter_id, class_name, spec_name)
            needed.add(pair)
            code = (row.get("report") or {}).get("code")
            if isinstance(code, str) and code:
                report_refs.setdefault(code, set()).add(pair)
                report_weight[code] = report_weight.get(code, 0) + 1

    # Fetch cached reports that were saved with a different wrapper shape.
    remaining = needed - set(totals)
    attempted: set[str] = set(cached_rankings)
    query = (
        "query($c:String!){ reportData { report(code:$c) { code "
        "rankings(timeframe: Historical) } } }"
    )
    while remaining:
        best_code = None
        best_score = 0
        for code, pairs in report_refs.items():
            if code in attempted:
                continue
            score = len(pairs & remaining)
            if score == 0:
                continue
            weight = report_weight.get(code, 0)
            if score > best_score or (score == best_score and weight > (report_weight.get(best_code, 0) if best_code else 0)):
                best_code = code
                best_score = score
        if best_code is None or client is None:
            break
        attempted.add(best_code)
        client.ensure_budget()
        response = client.graphql(query, {"c": best_code})
        (reports_dir / f"{best_code}.json").write_text(
            json.dumps(response, ensure_ascii=False), encoding="utf-8"
        )
        report = (response.get("data") or {}).get("reportData", {}).get("report") if isinstance(response, dict) else None
        if isinstance(report, dict):
            found = parse_report_rankings(report.get("rankings"))
            totals.update(found)
            log(f"  report {best_code}: +{len(found)} spec totals ({best_score} needed)")
        remaining = needed - set(totals)
    if remaining:
        log(f"  warning: {len(remaining)} class/spec totals were not found")
    return totals


def lua_string(value: str) -> str:
    escaped = (
        value.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\r", "")
    )
    return '"' + escaped + '"'


def lua_number(value: float) -> str:
    rounded = round(value, 2)
    if abs(rounded - round(rounded)) < 1e-9:
        return str(int(round(rounded)))
    return f"{rounded:.2f}".rstrip("0").rstrip(".")


def build_dataset(
    rankings: dict[int, list[dict]],
    totals: dict[tuple[int, str, str], int],
) -> tuple[list[str], list[dict]]:
    specs: set[str] = set()
    players: dict[str, dict] = {}
    encounters_by_id = {eid: (zone_id, name) for eid, zone_id, name in ENCOUNTERS}
    for encounter_id, rows in rankings.items():
        if encounter_id not in encounters_by_id:
            continue
        world_rank = 0
        class_rank: dict[str, int] = {}
        spec_rank: dict[tuple[str, str], int] = {}
        for row in rows:
            world_rank += 1
            class_name = row.get("class")
            spec_name = row.get("spec")
            if class_name not in CLASS_IDS or not spec_name:
                continue
            class_rank[class_name] = class_rank.get(class_name, 0) + 1
            pair = (class_name, spec_name)
            spec_rank[pair] = spec_rank.get(pair, 0) + 1
            if not is_us_pve(row):
                continue
            name = row.get("name")
            if not isinstance(name, str) or not name.strip():
                continue
            name = name.strip()
            specs.add(spec_name)
            key = name.lower()
            player = players.get(key)
            if player is None:
                player = {"name": name, "class": CLASS_IDS[class_name], "rows": []}
                players[key] = player
            total = totals.get((encounter_id, class_name, spec_name), 0)
            parse = 0.0
            if total > 0:
                parse = max(0.0, min(100.0, 100.0 * (1.0 - (spec_rank[pair] - 1) / total)))
            player["rows"].append(
                (
                    encounter_id,
                    parse if total > 0 else -1.0,
                    world_rank,
                    class_rank[class_name],
                    spec_rank[pair],
                    total,
                    spec_name,
                )
            )
    for player in players.values():
        seen = {}
        for row in player["rows"]:
            # A character should appear once per encounter; keep the best row.
            old = seen.get(row[0])
            if old is None or row[2] < old[2]:
                seen[row[0]] = row
        player["rows"] = sorted(seen.values(), key=lambda r: r[0])
    spec_list = sorted(specs)
    return spec_list, list(players.values())


def apply_manual(path: Path, spec_list: list[str], players: list[dict]) -> int:
    """Merge extra US PvE characters not present in the leaderboard pages."""
    if not path.is_file():
        return 0
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return 0
    class_ids = set(CLASS_IDS.values())
    by_key = {p["name"].lower(): p for p in players}
    merged_count = 0
    for key, item in (raw.get("players") or {}).items():
        if not isinstance(item, dict):
            continue
        name = item.get("name") or key
        class_id = item.get("class")
        if not isinstance(name, str) or not name.strip() or class_id not in class_ids:
            continue
        name = name.strip()
        rows = []
        for row in item.get("rows") or []:
            if not isinstance(row, dict):
                continue
            eid = row.get("encounter")
            spec_name = row.get("spec")
            if not isinstance(eid, int) or not isinstance(spec_name, str) or not spec_name:
                continue
            if spec_name not in spec_list:
                spec_list.append(spec_name)
            rows.append(
                (
                    eid,
                    float(row.get("parse", -1.0)),
                    int(row.get("worldRank", 0)),
                    int(row.get("classRank", 0)),
                    int(row.get("specRank", 0)),
                    int(row.get("total", 0)),
                    spec_name,
                )
            )
        if not rows:
            continue
        player = by_key.get(name.lower())
        if player is None:
            player = {"name": name, "class": class_id, "rows": []}
            players.append(player)
            by_key[name.lower()] = player
        merged = {r[0]: r for r in player["rows"]}
        for r in rows:
            old = merged.get(r[0])
            if old is None:
                merged[r[0]] = r
                continue
            # Keep leaderboard rows that have world/class/spec ranks; manual
            # rows only carry parse and spec. For rank-less rows, keep the
            # higher parse.
            old_has_ranks = old[2] > 0 or old[3] > 0 or old[4] > 0
            if not old_has_ranks and r[1] > old[1]:
                merged[r[0]] = r
        player["rows"] = sorted(merged.values(), key=lambda r: r[0])
        merged_count += 1
    spec_list.sort()
    return merged_count


# Persistent rotation state -------------------------------------------------


def state_paths(state_dir: Path) -> dict[str, Path]:
    return {
        "totals": state_dir / "wcl_totals_us.json",
        "leaderboard": state_dir / "wcl_leaderboard_us.json",
        "slices": state_dir / "wcl_slice_us.json",
        "rotation": state_dir / "wcl_rotation.json",
    }


def load_json_file(path: Path, default):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return default


def write_json_file(path: Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".tmp")
    text = json.dumps(data, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    tmp.write_text(text + "\n", encoding="utf-8", newline="\n")
    tmp.replace(path)


def save_totals(path: Path, totals: dict[tuple[int, str, str], int], updated_at: str) -> None:
    nested: dict[str, dict[str, int]] = {}
    for (encounter_id, class_name, spec_name), total in totals.items():
        nested.setdefault(str(encounter_id), {})[f"{class_name}|{spec_name}"] = int(total)
    write_json_file(path, {"updatedAt": updated_at, "totals": nested})


def load_totals(path: Path) -> dict[tuple[int, str, str], int]:
    raw = load_json_file(path, {})
    totals: dict[tuple[int, str, str], int] = {}
    for encounter_text, items in (raw.get("totals") or {}).items():
        try:
            encounter_id = int(encounter_text)
        except (TypeError, ValueError):
            continue
        if not isinstance(items, dict):
            continue
        for key, total in items.items():
            if "|" not in key:
                continue
            class_name, spec_name = key.split("|", 1)
            try:
                totals[(encounter_id, class_name, spec_name)] = int(total)
            except (TypeError, ValueError):
                continue
    return totals


def make_leaderboard_state(
    rankings: dict[int, list[dict]],
    totals: dict[tuple[int, str, str], int],
    updated_at: str,
) -> dict:
    _spec_list, players = build_dataset(rankings, totals)
    encounters: dict[str, dict] = {
        str(encounter_id): {"fetchedAt": updated_at, "players": {}}
        for encounter_id, _zone_id, _name in ENCOUNTERS
    }
    for player in players:
        key = player["name"].lower()
        for row in player["rows"]:
            encounter_id, parse, world_rank, class_rank, spec_rank, total, spec_name = row
            bucket = encounters.setdefault(
                str(encounter_id), {"fetchedAt": updated_at, "players": {}}
            )
            bucket["players"][key] = [
                player["name"],
                player["class"],
                round(float(parse), 2),
                int(world_rank),
                int(class_rank),
                int(spec_rank),
                int(total),
                spec_name,
            ]
    return encounters


def build_from_state(leaderboard_state: dict, slice_state: dict) -> tuple[list[str], list[dict]]:
    specs: set[str] = set()
    valid_classes = set(CLASS_IDS.values())
    players_meta: dict[str, tuple[str, int, dict[int, tuple]]] = {}
    for encounter_text, bucket in (leaderboard_state.get("encounters") or {}).items():
        try:
            encounter_id = int(encounter_text)
        except (TypeError, ValueError):
            continue
        if not isinstance(bucket, dict):
            continue
        for key, row in (bucket.get("players") or {}).items():
            if not isinstance(row, list) or len(row) < 8:
                continue
            name, class_id, parse, world_rank, class_rank, spec_rank, total, spec_name = row
            if (
                not isinstance(name, str)
                or not name.strip()
                or class_id not in valid_classes
                or not isinstance(spec_name, str)
                or not spec_name
            ):
                continue
            specs.add(spec_name)
            meta = players_meta.get(key)
            if meta is None:
                meta = (name.strip(), int(class_id), {})
                players_meta[key] = meta
            if meta[1] != int(class_id):
                continue
            meta[2][encounter_id] = (
                encounter_id,
                float(parse),
                int(world_rank),
                int(class_rank),
                int(spec_rank),
                int(total),
                spec_name,
            )
    for key, item in (slice_state.get("players") or {}).items():
        if not isinstance(item, dict):
            continue
        name = item.get("name")
        class_id = item.get("class")
        if not isinstance(name, str) or not name.strip() or class_id not in valid_classes:
            continue
        meta = players_meta.get(key)
        if meta is None:
            meta = (name.strip(), int(class_id), {})
            players_meta[key] = meta
        if meta[1] != int(class_id):
            continue
        for row in item.get("rows") or []:
            if not isinstance(row, list) or len(row) < 5:
                continue
            encounter_id, parse, spec_rank, total, spec_name = row
            if not isinstance(spec_name, str) or not spec_name:
                continue
            specs.add(spec_name)
            old = meta[2].get(encounter_id)
            if old is not None:
                old_is_overall = old[2] > 0 or old[3] > 0
                if old_is_overall or old[1] >= float(parse):
                    continue
            meta[2][encounter_id] = (
                int(encounter_id),
                float(parse),
                0,
                0,
                int(spec_rank),
                int(total),
                spec_name,
            )
    players: list[dict] = []
    for name, class_id, rows_by_encounter in players_meta.values():
        if rows_by_encounter:
            players.append(
                {
                    "name": name,
                    "class": class_id,
                    "rows": sorted(rows_by_encounter.values(), key=lambda r: r[0]),
                }
            )
    return sorted(specs), players


def log_snapshot(result: Path, players: list[dict], manual_count: int, updated_at: str) -> None:
    pve_rows = sum(len(p["rows"]) for p in players)
    missing_parse = sum(1 for p in players for r in p["rows"] if r[1] < 0)
    size_mb = result.stat().st_size / (1024 * 1024)
    log(
        f"Wrote {result}: {len(players)} US PvE players, {pve_rows} boss rows, "
        f"{size_mb:.2f} MB, snapshot {updated_at}"
        + (f", {manual_count} manual players" if manual_count else "")
        + (f", {missing_parse} rows without parse totals" if missing_parse else "")
    )


# Warcraft Logs rotation fetching ------------------------------------------


def _is_rate_limit_message(message: str) -> bool:
    lowered = message.lower()
    return any(
        token in lowered
        for token in ("rate limit", "budget", "too many", "exceeded", "maximum page")
    )


def fetch_rankings_page(
    client: WclClient,
    encounter_id: int,
    page: int,
    class_name: str | None = None,
    spec_name: str | None = None,
) -> tuple[list[dict], bool]:
    if class_name and spec_name:
        query = (
            "query($e:Int!,$p:Int!,$c:String!,$s:String!){ worldData { encounter(id:$e) { "
            "characterRankings(page:$p, className:$c, specName:$s) } } }"
        )
        variables = {"e": encounter_id, "p": page, "c": class_name, "s": spec_name}
    else:
        query = (
            "query($e:Int!,$p:Int!){ worldData { encounter(id:$e) { "
            "characterRankings(page:$p) } } }"
        )
        variables = {"e": encounter_id, "p": page}
    last_problem = ""
    for attempt in range(3):
        response = client.graphql(query, variables)
        if not isinstance(response, dict):
            response = {}
        http_error = response.get("http_error")
        if http_error == 429:
            raise BudgetStop("Warcraft Logs returned HTTP 429 (rate limit).")
        if http_error or response.get("error"):
            last_problem = f"http_error={http_error} error={response.get('error')}"
            if attempt < 2:
                time.sleep(5)
                continue
            raise RuntimeError(f"Warcraft Logs ranking request failed: {last_problem}")
        errors = response.get("errors")
        if errors:
            message = "; ".join(
                str(item.get("message", item)) if isinstance(item, dict) else str(item)
                for item in errors
            )
            if _is_rate_limit_message(message):
                raise BudgetStop(message)
            last_problem = message
            raise RuntimeError(f"Warcraft Logs ranking query error: {message}")
        data = response.get("data") or {}
        world_data = data.get("worldData") if isinstance(data, dict) else None
        encounter = world_data.get("encounter") if isinstance(world_data, dict) else None
        payload = encounter.get("characterRankings") if isinstance(encounter, dict) else None
        if not payload:
            return [], False
        if isinstance(payload, str):
            try:
                payload = json.loads(payload)
            except ValueError as exc:
                raise RuntimeError(f"Unexpected characterRankings payload: {exc}") from exc
        if not isinstance(payload, dict):
            return [], False
        payload_error = payload.get("error")
        if payload_error:
            message = str(payload_error)
            if _is_rate_limit_message(message):
                raise BudgetStop(message)
            log(f"  warning: encounter {encounter_id} page {page} returned: {message}")
            return [], False
        rows = payload.get("rankings") or []
        if not isinstance(rows, list):
            rows = []
        return rows, bool(payload.get("hasMorePages"))
    raise RuntimeError(f"Warcraft Logs ranking request failed: {last_problem}")


def fetch_overall_encounter(
    client: WclClient,
    encounter_id: int,
    totals: dict[tuple[int, str, str], int],
) -> tuple[dict[str, list], int]:
    rows: list[dict] = []
    pages_used = 0
    for page in range(1, MAX_PAGE + 1):
        page_rows, has_more = fetch_rankings_page(client, encounter_id, page)
        pages_used += 1
        rows.extend(page_rows)
        if not page_rows or not has_more:
            break
        time.sleep(0.12)
    world_rank = 0
    class_rank: dict[str, int] = {}
    spec_rank: dict[tuple[str, str], int] = {}
    players: dict[str, list] = {}
    for row in rows:
        world_rank += 1
        class_name = row.get("class")
        spec_name = row.get("spec")
        if class_name not in CLASS_IDS or not spec_name:
            continue
        class_rank[class_name] = class_rank.get(class_name, 0) + 1
        pair = (class_name, spec_name)
        spec_rank[pair] = spec_rank.get(pair, 0) + 1
        if not is_us_pve(row):
            continue
        name = row.get("name")
        if not isinstance(name, str) or not name.strip():
            continue
        name = name.strip()
        key = name.lower()
        old = players.get(key)
        if old is not None and old[3] <= world_rank:
            continue
        total = totals.get((encounter_id, class_name, spec_name), 0)
        parse = -1.0
        if total > 0:
            parse = max(0.0, min(100.0, 100.0 * (1.0 - (spec_rank[pair] - 1) / total)))
        players[key] = [
            name,
            CLASS_IDS[class_name],
            round(parse, 2),
            world_rank,
            class_rank[class_name],
            spec_rank[pair],
            total,
            spec_name,
        ]
    return players, pages_used


def fetch_slice_job(
    client: WclClient,
    encounter_id: int,
    class_name: str,
    spec_name: str,
    totals: dict[tuple[int, str, str], int],
) -> tuple[dict[str, list], int]:
    total = totals.get((encounter_id, class_name, spec_name), 0)
    rows_out: dict[str, list] = {}
    pages_used = 0
    rank_base = 0
    for page in range(1, MAX_PAGE + 1):
        page_rows, has_more = fetch_rankings_page(client, encounter_id, page, class_name, spec_name)
        pages_used += 1
        for index, row in enumerate(page_rows):
            rank = rank_base + index + 1
            if not is_us_pve(row):
                continue
            if row.get("class") != class_name or row.get("spec") != spec_name:
                continue
            name = row.get("name")
            if not isinstance(name, str) or not name.strip() or total <= 0:
                continue
            parse = max(0.0, min(100.0, 100.0 * (1.0 - (rank - 1) / total)))
            key = name.strip().lower()
            old = rows_out.get(key)
            if old is not None and old[1] >= parse:
                continue
            rows_out[key] = [
                name.strip(),
                CLASS_IDS[class_name],
                round(parse, 2),
                rank,
                total,
                spec_name,
            ]
        rank_base += len(page_rows)
        if not page_rows or not has_more:
            break
        time.sleep(0.12)
    return rows_out, pages_used


def merge_slice_job(
    slice_state: dict,
    leaderboard_state: dict,
    encounter_id: int,
    class_name: str,
    spec_name: str,
    job_rows: dict[str, list],
    updated_at: str,
) -> int:
    bucket = (leaderboard_state.get("encounters") or {}).get(str(encounter_id)) or {}
    overall_keys = set((bucket.get("players") or {}).keys())
    players = slice_state.setdefault("players", {})
    added = 0
    for key, row in job_rows.items():
        if key in overall_keys:
            continue
        name, class_id, parse, spec_rank, total, spec = row
        item = players.get(key)
        if item is None:
            item = {"name": name, "class": class_id, "rows": []}
            players[key] = item
        elif item.get("class") != class_id:
            continue
        rows = item.get("rows") or []
        new_row = [int(encounter_id), float(parse), int(spec_rank), int(total), spec]
        replaced = False
        for index, old in enumerate(rows):
            if isinstance(old, list) and old and old[0] == encounter_id:
                if float(old[1]) < float(parse):
                    rows[index] = new_row
                    added += 1
                replaced = True
                break
        if not replaced:
            rows.append(new_row)
            added += 1
        rows.sort(key=lambda r: r[0])
        item["rows"] = rows
    slice_state["updatedAt"] = updated_at
    return added


def init_state_from_cache(cache: Path, state_dir: Path, updated_at: str) -> None:
    rankings = crawl_pages(None, cache, False)
    missing = [encounter_id for encounter_id, _zone, _name in ENCOUNTERS if not rankings.get(encounter_id)]
    if missing:
        raise SystemExit(f"Offline cache is missing encounters: {missing}")
    totals = gather_totals(None, cache, rankings, False)
    paths = state_paths(state_dir)
    save_totals(paths["totals"], totals, updated_at)
    leaderboard = {
        "updatedAt": updated_at,
        "encounters": make_leaderboard_state(rankings, totals, updated_at),
    }
    write_json_file(paths["leaderboard"], leaderboard)
    if not paths["slices"].is_file():
        write_json_file(paths["slices"], {"updatedAt": updated_at, "players": {}})
    if not paths["rotation"].is_file():
        write_json_file(paths["rotation"], {"nextBoss": 0, "nextSliceJob": 0, "updatedAt": updated_at})
    log(
        f"Seeded rotation state: {len(totals)} spec totals, "
        f"{len(leaderboard['encounters'])} overall boss leaderboards"
    )


def update_readme(path: Path | None, updated_at: str, players: list[dict]) -> None:
    """Update the rankings snapshot line in the repository README."""
    if not path:
        return
    path = Path(path)
    if not path.is_file():
        return
    raw = path.read_bytes().decode("utf-8")
    date = updated_at[:10]
    count = f"{len(players):,}"
    updated, replacements = re.subn(
        r"(WildInfo's Warcraft Logs US PvE Forever rankings \()snapshot [^,]+, [\d,]+ players(\) are embedded)",
        lambda match: f"{match.group(1)}snapshot {date}, {count} players{match.group(2)}",
        raw,
        count=1,
    )
    if replacements and updated != raw:
        path.write_bytes(updated.encode("utf-8"))
        log(f"Updated {path.name}: Warcraft Logs snapshot {date}, {count} players")


def build_from_state_files(
    state_dir: Path, out: Path, manual: Path, updated_at: str, readme: Path | None = None
) -> int:
    paths = state_paths(state_dir)
    leaderboard = load_json_file(paths["leaderboard"], {})
    if not isinstance(leaderboard.get("encounters"), dict) or not leaderboard["encounters"]:
        raise SystemExit(
            "Rotation state is missing wcl_leaderboard_us.json. Run --init-state first."
        )
    slice_state = load_json_file(paths["slices"], {"players": {}})
    if not isinstance(slice_state, dict):
        slice_state = {"players": {}}
    spec_list, players = build_from_state(leaderboard, slice_state)
    manual_count = apply_manual(manual, spec_list, players)
    write_lua(out, spec_list, players, updated_at)
    log_snapshot(out, players, manual_count, updated_at)
    update_readme(readme, updated_at, players)
    return 0


def rotate_update(
    client: WclClient,
    state_dir: Path,
    out: Path,
    manual: Path,
    max_bosses: int,
    max_slice_jobs: int,
    updated_at: str,
    readme: Path | None = None,
) -> bool:
    paths = state_paths(state_dir)
    totals = load_totals(paths["totals"])
    if not totals:
        raise SystemExit("Rotation state is missing wcl_totals_us.json. Run --init-state first.")
    leaderboard = load_json_file(paths["leaderboard"], {})
    if not isinstance(leaderboard.get("encounters"), dict) or not leaderboard["encounters"]:
        raise SystemExit(
            "Rotation state is missing wcl_leaderboard_us.json. Run --init-state first."
        )
    slice_state = load_json_file(paths["slices"], {"players": {}})
    if not isinstance(slice_state, dict):
        slice_state = {"players": {}}
    if not isinstance(slice_state.get("players"), dict):
        slice_state["players"] = {}
    rotation = load_json_file(paths["rotation"], {})
    if not isinstance(rotation, dict):
        rotation = {}
    limits = client.rate_limit()
    if not limits:
        log("rotation: could not read the Warcraft Logs rate limit; skipping this run")
        return False
    db_limit = limits.get("databaseLimitPerHour") or 250
    db_spent = float(limits.get("databasePointsSpentThisHour") or 0)
    app_limit = limits.get("limitPerHour") or 1000
    app_spent = float(limits.get("pointsSpentThisHour") or 0)
    budget_pages = max(
        0,
        min(
            int(db_limit - db_spent - PAGE_RESERVE_DB),
            int((app_limit - app_spent - PAGE_RESERVE_APP) / 2),
        ),
    )
    log(
        f"rotation: budget {budget_pages} ranking pages "
        f"(database {db_spent:.0f}/{db_limit}, application {app_spent:.0f}/{app_limit})"
    )
    if budget_pages < 20:
        log("rotation: hourly budget is too low for one job; no requests this run")
        return False
    boss_order = [encounter_id for encounter_id, _zone, _name in ENCOUNTERS]
    slice_jobs = [(c, s, eid) for (c, s) in SLICES for eid in boss_order]
    next_boss = int(rotation.get("nextBoss") or 0) % len(boss_order)
    next_slice = int(rotation.get("nextSliceJob") or 0) % len(slice_jobs)
    used = 0
    bosses_done = 0
    slices_done = 0
    bosses_total = 0
    slices_total = 0
    try:
        while bosses_done < max_bosses and budget_pages - used >= 20:
            encounter_id = boss_order[next_boss]
            log(f"rotation: overall boss {encounter_id} (budget left {budget_pages - used} pages)")
            players, pages_used = fetch_overall_encounter(client, encounter_id, totals)
            used += pages_used
            leaderboard.setdefault("encounters", {})[str(encounter_id)] = {
                "fetchedAt": updated_at,
                "players": players,
            }
            next_boss = (next_boss + 1) % len(boss_order)
            bosses_done += 1
            bosses_total += 1
            log(f"  {len(players)} US PvE players in {pages_used} pages")
        while slices_done < max_slice_jobs and budget_pages - used >= 20:
            class_name, spec_name, encounter_id = slice_jobs[next_slice]
            log(
                f"rotation: slice {class_name} {spec_name} boss {encounter_id} "
                f"(budget left {budget_pages - used} pages)"
            )
            job_rows, pages_used = fetch_slice_job(
                client, encounter_id, class_name, spec_name, totals
            )
            used += pages_used
            added = merge_slice_job(
                slice_state, leaderboard, encounter_id, class_name, spec_name, job_rows, updated_at
            )
            next_slice = (next_slice + 1) % len(slice_jobs)
            slices_done += 1
            slices_total += 1
            log(f"  {len(job_rows)} US PvE rows in {pages_used} pages ({added} new/updated)")
    except BudgetStop as exc:
        log(f"rotation: budget stop after {used} pages: {exc}")
    if bosses_done == 0 and slices_done == 0:
        log("rotation: no jobs completed; nothing to write")
        return False
    rotation["nextBoss"] = next_boss
    rotation["nextSliceJob"] = next_slice
    rotation["updatedAt"] = updated_at
    leaderboard["updatedAt"] = updated_at
    spec_list, players = build_from_state(leaderboard, slice_state)
    manual_count = apply_manual(manual, spec_list, players)
    write_lua(out, spec_list, players, updated_at)
    write_json_file(paths["leaderboard"], leaderboard)
    write_json_file(paths["slices"], slice_state)
    write_json_file(paths["rotation"], rotation)
    log(
        f"rotation: {bosses_total} overall bosses, {slices_total} slices, {used} pages; "
        f"next overall boss {next_boss}, next slice job {next_slice}/{len(slice_jobs)}"
    )
    log_snapshot(out, players, manual_count, updated_at)
    update_readme(readme, updated_at, players)
    return True


def write_lua(path: Path, spec_list: list[str], players: list[dict], updated_at: str) -> None:
    spec_index = {name: i + 1 for i, name in enumerate(spec_list)}
    lines = [
        "-- Generated by .github/scripts/update_wildinfo_wcl.py from the public",
        "-- Warcraft Logs v2 API. WoW Forever, US PvE (Normal) players only.",
        "-- Data snapshot: " + updated_at,
        "-- Row fields: encounter id, parse %, world rank, class rank, spec rank,",
        "-- ranked parses for the spec, spec name index.",
        "local _, addonNS = ...",
        "addonNS.WildInfoWclData = {",
        f'  updatedAt = {lua_string(updated_at)},',
        "  zones = {",
    ]
    for zone_id, name in ZONES:
        lines.append(f"    {{{zone_id}, {lua_string(name)}}},")
    lines.append("  },")
    lines.append("  encounters = {")
    for encounter_id, zone_id, name in ENCOUNTERS:
        lines.append(f"    {{{encounter_id}, {zone_id}, {lua_string(name)}}},")
    lines.append("  },")
    lines.append("  specs = {")
    for name in spec_list:
        lines.append(f"    {lua_string(name)},")
    lines.append("  },")
    lines.append("  players = {")
    for player in sorted(players, key=lambda p: (p["name"].lower(), p["class"])):
        key = player["name"].lower()
        row_parts = []
        for (eid, parse, world_rank, cr, sr, total, spec_name) in player["rows"]:
            parse_text = "-1" if parse < 0 else lua_number(parse)
            row_parts.append(
                f"{{{eid},{parse_text},{world_rank},{cr},{sr},{total},{spec_index[spec_name]}}}"
            )
        rows_text = ",".join(row_parts)
        lines.append(
            f"    [{lua_string(key)}] = {{ name = {lua_string(player['name'])}, "
            f"class = {player['class']}, rows = {{{rows_text}}} }},"
        )
    lines.extend(["  },", "}", ""])
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines), encoding="utf-8", newline="\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", type=Path, default=Path(tempfile.gettempdir()) / "wildspark-wcl-cache")
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--manual", type=Path, default=MANUAL)
    parser.add_argument("--credentials-file", type=Path)
    parser.add_argument("--client-id", default="")
    parser.add_argument("--client-secret", default="")
    parser.add_argument("--wait", action="store_true", help="wait for hourly Warcraft Logs budget resets")
    parser.add_argument("--allow-partial", action="store_true", help="build from cached encounters even if some pages are missing")
    parser.add_argument("--fresh", action="store_true", help="ignore cached pages and reports and scan again")
    parser.add_argument("--offline", action="store_true", help="build only from the cache, with no API calls")
    parser.add_argument("--rotate", action="store_true", help="fetch one bounded hourly batch (overall bosses and class/spec slices) and update state")
    parser.add_argument("--init-state", action="store_true", help="seed rotation state from the cached leaderboard pages and reports, then build")
    parser.add_argument("--from-state", action="store_true", help="build the Lua snapshot from the rotation state files only")
    parser.add_argument("--readme", type=Path, help="also update the rankings snapshot line in this README file")
    parser.add_argument("--state-dir", type=Path, default=STATE_DIR)
    parser.add_argument("--max-bosses", type=int, default=BOSSES_PER_RUN)
    parser.add_argument("--max-slice-jobs", type=int, default=MAX_SLICE_JOBS)
    args = parser.parse_args()

    cache = args.cache.resolve()
    state_dir = args.state_dir.resolve()
    updated_at = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    if args.init_state:
        init_state_from_cache(cache, state_dir, updated_at)
        return build_from_state_files(state_dir, args.out, args.manual, updated_at, args.readme)
    if args.from_state:
        return build_from_state_files(state_dir, args.out, args.manual, updated_at, args.readme)
    if args.rotate:
        client_id = args.client_id or os.environ.get("WCL_CLIENT_ID", "")
        client_secret = args.client_secret or os.environ.get("WCL_CLIENT_SECRET", "")
        if not client_id or not client_secret:
            client_id, client_secret = get_credentials(args)
        client = WclClient(client_id, client_secret, cache, args.wait)
        try:
            rotate_update(
                client,
                state_dir,
                args.out,
                args.manual,
                max(0, args.max_bosses),
                max(0, args.max_slice_jobs),
                updated_at,
                args.readme,
            )
        except BudgetStop as exc:
            print(str(exc), file=sys.stderr)
            return 2
        return 0
    client = None
    if args.offline:
        rankings = crawl_pages(None, cache, False)
        missing = [eid for eid, _z, _n in ENCOUNTERS if not rankings.get(eid)]
        if missing:
            print(f"Offline cache is missing encounters: {missing}", file=sys.stderr)
            return 2
        totals = gather_totals(None, cache, rankings, False)
    else:
        client_id = args.client_id or os.environ.get("WCL_CLIENT_ID", "")
        client_secret = args.client_secret or os.environ.get("WCL_CLIENT_SECRET", "")
        if not client_id or not client_secret:
            client_id, client_secret = get_credentials(args)
        client = WclClient(client_id, client_secret, cache, args.wait)
        log("Scanning Warcraft Logs Forever leaderboards (US PvE only)...")
        try:
            rankings = crawl_pages(client, cache, args.fresh)
            missing = [eid for eid, _z, _n in ENCOUNTERS if not rankings.get(eid)]
            if missing and not args.allow_partial:
                print(
                    f"Missing cached leaderboard pages for encounters: {missing}. "
                    "Run again with --wait or after the hourly budget reset.",
                    file=sys.stderr,
                )
                return 2
            log("Fetching class/spec parse totals from Forever reports...")
            totals = gather_totals(client, cache, rankings, args.fresh)
        except BudgetStop as exc:
            print(str(exc), file=sys.stderr)
            return 2

    spec_list, players = build_dataset(rankings, totals)
    manual_count = apply_manual(args.manual, spec_list, players)
    updated_at = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    write_lua(args.out, spec_list, players, updated_at)
    log_snapshot(args.out, players, manual_count, updated_at)
    update_readme(args.readme, updated_at, players)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
