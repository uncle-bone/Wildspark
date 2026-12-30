#!/usr/bin/env python3
"""Install a WildSpark release ZIP into the local WoW Forever AddOns folder.

Run after every build:
    python .github/scripts/install_local_wildspark.py --version 2.15.10
With no --version it installs the latest GitHub release.
Use --zip to install from a local WildSpark ZIP, and --addons-dir to use
another AddOns folder.
"""

import argparse
import json
import os
import re
import shutil
import sys
import tempfile
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

REPO = "uncle-bone/Wildspark"
DEFAULT_ADDONS = Path(r"C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns")
DOWNLOAD_URL = "https://github.com/{repo}/releases/download/v{version}/WildSpark-{version}.zip"
LATEST_API = "https://api.github.com/repos/{repo}/releases/latest"
USER_AGENT = "WildSpark-local-installer"


def fail(message):
    print("ERROR: " + message, file=sys.stderr)
    sys.exit(1)


def request(url, headers=None, timeout=120):
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, **(headers or {})})
    try:
        return urllib.request.urlopen(req, timeout=timeout)
    except urllib.error.HTTPError as exc:
        fail("download failed (HTTP %s): %s" % (exc.code, url))
    except (urllib.error.URLError, OSError) as exc:
        fail("download failed: %s (%s)" % (url, exc))


def download(url, dest):
    with request(url) as response, open(dest, "wb") as out:
        shutil.copyfileobj(response, out)


def latest_release(repo):
    with request(LATEST_API.format(repo=repo), headers={"Accept": "application/vnd.github+json"}, timeout=60) as response:
        try:
            data = json.load(response)
        except ValueError:
            fail("GitHub returned an unexpected answer for the latest release")
    tag = data.get("tag_name") or ""
    version = tag[1:] if tag[:1] in ("v", "V") else tag
    if not re.match(r"^\d+(\.\d+)+$", version):
        fail("latest release tag is not a version: %r" % tag)
    assets = data.get("assets") or []
    asset = next((a for a in assets if a.get("name") == "WildSpark-%s.zip" % version), None)
    if asset is None:
        asset = next((a for a in assets if (a.get("name") or "").startswith("WildSpark-") and a.get("name").endswith(".zip")), None)
    if asset is None:
        fail("release %s has no WildSpark ZIP asset" % tag)
    return version, asset["browser_download_url"]


def inspect_zip(zip_path, expected_version=None):
    if not zipfile.is_zipfile(str(zip_path)):
        fail("not a ZIP file: %s" % zip_path)
    with zipfile.ZipFile(str(zip_path)) as zf:
        infos = zf.infolist()
        if not infos:
            fail("ZIP is empty: %s" % zip_path)
        roots = set()
        for info in infos:
            name = info.filename.replace("\\", "/")
            if name.startswith("/") or re.match(r"^[A-Za-z]:", name):
                fail("unsafe path in ZIP: %r" % info.filename)
            parts = [p for p in name.split("/") if p not in ("", ".")]
            if any(p == ".." for p in parts):
                fail("unsafe path in ZIP: %r" % info.filename)
            if parts:
                roots.add(parts[0])
        if roots != {"WildSpark"}:
            fail("ZIP must contain one top-level WildSpark folder; found: %s" % ", ".join(sorted(roots)) or "nothing")
        try:
            toc = zf.read("WildSpark/WildSpark.toc").decode("utf-8", "replace")
        except KeyError:
            fail("ZIP has no WildSpark/WildSpark.toc: %s" % zip_path)
        version, layers = None, None
        for line in toc.splitlines():
            line = line.rstrip("\r")
            if line.startswith("## Version:"):
                version = line.split(":", 1)[1].strip()
            elif line.startswith("## X-WildLayers-Version:"):
                layers = line.split(":", 1)[1].strip()
        if not version:
            fail("WildSpark.toc in the ZIP has no Version line")
        if expected_version and version != expected_version:
            fail("ZIP is WildSpark %s, expected %s" % (version, expected_version))
        files = sum(1 for info in infos if not info.is_dir())
        return {"version": version, "layers": layers or "?", "files": files}


def find_target(addons_dir):
    existing = None
    for entry in addons_dir.iterdir():
        if entry.is_dir() and entry.name.lower() == "wildspark":
            existing = entry
            break
    if existing is None:
        return addons_dir / "WildSpark"
    return existing


def read_installed_version(target):
    toc_path = target / "WildSpark.toc"
    if not toc_path.is_file():
        return None
    toc = toc_path.read_text(encoding="utf-8", errors="replace")
    for line in toc.splitlines():
        if line.startswith("## Version:"):
            return line.split(":", 1)[1].strip()
    return None


def install(zip_path, meta, addons_dir):
    addons_dir = Path(addons_dir)
    if not addons_dir.is_dir():
        fail("AddOns folder not found: %s" % addons_dir)
    target = find_target(addons_dir)
    if target.exists() and not target.is_dir():
        fail("installed WildSpark path is not a folder: %s" % target)

    try:
        staging = Path(tempfile.mkdtemp(prefix=".wildspark-install-", dir=str(addons_dir)))
    except OSError as exc:
        fail("AddOns folder is not writable: %s (%s)" % (addons_dir, exc))
    backup = None
    try:
        try:
            with zipfile.ZipFile(str(zip_path)) as zf:
                zf.extractall(str(staging))
        except (zipfile.BadZipFile, OSError) as exc:
            fail("could not unpack the ZIP: %s" % exc)
        new_dir = staging / "WildSpark"
        if not (new_dir / "WildSpark.toc").is_file():
            fail("unpacked ZIP has no WildSpark/WildSpark.toc")

        if target.exists():
            backup = addons_dir / ("%s.old-%s-%d" % (target.name, time.strftime("%Y%m%d-%H%M%S"), os.getpid()))
            try:
                os.rename(str(target), str(backup))
            except OSError as exc:
                fail("could not move the old WildSpark folder aside (close the game and try again): %s" % exc)
        try:
            os.rename(str(new_dir), str(target))
        except OSError as exc:
            if backup is not None and backup.exists() and not target.exists():
                try:
                    os.rename(str(backup), str(target))
                except OSError:
                    pass
            fail("could not put the new WildSpark folder in place (the old copy was restored): %s" % exc)
        if backup is not None:
            shutil.rmtree(str(backup), ignore_errors=True)
            if backup.exists():
                print("WARNING: could not remove the old copy; delete it later: %s" % backup, file=sys.stderr)
    finally:
        shutil.rmtree(str(staging), ignore_errors=True)

    installed = read_installed_version(target)
    if installed != meta["version"]:
        fail("installed folder reports version %s, expected %s" % (installed, meta["version"]))
    print("Installed WildSpark %s (WildLayers %s, %d files) into %s" % (installed, meta["layers"], meta["files"], target))
    return target


def main():
    parser = argparse.ArgumentParser(description="Install a WildSpark release into the WoW Forever AddOns folder.")
    parser.add_argument("--version", help="Release version to download and install (default: latest GitHub release)")
    parser.add_argument("--zip", help="Install from a local WildSpark release ZIP instead of downloading")
    parser.add_argument("--addons-dir", default=os.environ.get("WILDSPARK_ADDONS_DIR", str(DEFAULT_ADDONS)),
                        help="WoW Forever Interface/AddOns folder (default: %s)" % DEFAULT_ADDONS)
    parser.add_argument("--repo", default=REPO, help="GitHub repository (default: %s)" % REPO)
    args = parser.parse_args()

    expected = args.version.strip().lstrip("vV") if args.version else None
    if expected is not None and not re.match(r"^\d+(\.\d+)+$", expected):
        fail("version is not a number like 2.15.10: %r" % args.version)

    tmp_zip = None
    try:
        if args.zip:
            zip_path = Path(args.zip)
            if not zip_path.is_file():
                fail("ZIP not found: %s" % zip_path)
            meta = inspect_zip(zip_path, expected)
            source = str(zip_path)
        else:
            if expected:
                version, url = expected, DOWNLOAD_URL.format(repo=args.repo, version=expected)
            else:
                version, url = latest_release(args.repo)
            fd, tmp_name = tempfile.mkstemp(prefix="wildspark-", suffix=".zip")
            os.close(fd)
            tmp_zip = tmp_name
            download(url, tmp_name)
            meta = inspect_zip(tmp_name, version)
            zip_path = Path(tmp_name)
            source = url
        target = install(zip_path, meta, args.addons_dir)
        print("Source: " + source)
        print("Restart the game (or reload the UI) before you use the new build.")
        return 0
    finally:
        if tmp_zip and os.path.exists(tmp_zip):
            try:
                os.unlink(tmp_zip)
            except OSError:
                pass


if __name__ == "__main__":
    sys.exit(main())
