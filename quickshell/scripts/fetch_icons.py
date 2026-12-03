#!/usr/bin/env python3
"""Vendor the shell's UI icons from Iconify.

Runtime network access is deliberately avoided: run this once (or when the
manifest changes) and commit the resulting SVGs. The batch endpoint gives us a
single request for the whole Tabler set; per-icon jsDelivr downloads are the
fallback if the API rate-limits us.
"""

import json
import re
import sys
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "icons"
MANIFEST = ROOT / "manifest.json"
UA = {"User-Agent": "Mozilla/5.0"}
PACK = "tabler"


def get(url, attempts=2):
    last = None
    for index in range(attempts):
        try:
            request = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(request, timeout=30) as response:
                return response.read()
        except Exception as error:
            last = error
            if index + 1 < attempts:
                time.sleep(2 + index * 3)
    raise last


def wrap(body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" '
            'viewBox="0 0 24 24">' + body + "</svg>\n")


def fetch_jsdelivr(remote):
    url = ("https://cdn.jsdelivr.net/npm/@tabler/icons@latest/"
           "icons/outline/" + remote + ".svg")
    return get(url).decode("utf-8")


def main():
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    icons = manifest.get("icons", {})
    if not icons:
        print("manifest has no icons")
        return 1

    remotes = sorted(set(icons.values()))
    remote_to_svg = {}
    api = ("https://api.iconify.design/" + PACK + ".json?icons="
           + ",".join(remotes) + "&height=24")
    try:
        data = json.loads(get(api).decode("utf-8"))
        for name, icon in (data.get("icons") or {}).items():
            remote_to_svg[name] = wrap(icon.get("body", ""))
        missing = data.get("not_found") or []
    except Exception as error:
        print("batch fetch failed:", error)
        missing = remotes

    for remote in missing:
        try:
            remote_to_svg[remote] = fetch_jsdelivr(remote)
            print("fallback:", remote)
        except Exception as error:
            print("missing:", remote, error)

    theme = (ROOT.parent / "config" / "theme.js").read_text(encoding="utf-8")
    tones = {}
    for match in re.finditer(
            r'var\s+(textPrimary|textSecondary|textMuted|accentText|accent|hot)'
            r'\s*=\s*"(#[0-9a-fA-F]{6})"', theme):
        tones[match.group(1)] = match.group(2)
    if not tones:
        print("could not read theme tones")
        return 1

    failed = []
    for local, remote in icons.items():
        svg = remote_to_svg.get(remote)
        if not svg:
            failed.append(local)
            continue

        # The base file is already colored so previewers never show black
        # currentColor; Icon.qml reads one of the tone directories.
        (ROOT / (local + ".svg")).write_text(
            svg.replace("currentColor", tones["textPrimary"]),
            encoding="utf-8")
        for tone, color in tones.items():
            target = ROOT / tone
            target.mkdir(exist_ok=True)
            (target / (local + ".svg")).write_text(
                svg.replace("currentColor", color), encoding="utf-8")
        print("wrote", local, "<-", remote)

    (ROOT / "README.md").write_text(
        "# UI icons\n\n"
        "SVG chrome icons are vendored from [Tabler Icons]"
        "(https://tabler.io/icons) through Iconify. Tabler is MIT licensed.\n\n"
        "Each icon is pre-tinted into `textPrimary`, `textSecondary`, `textMuted`,"
        " `accentText`, `accent` and `hot` directories so the QML side does not"
        " need a colorization effect.\n\n"
        "Run `python3 ../scripts/fetch_icons.py` after editing `manifest.json`.\n"
        "The shell does not call Iconify at runtime.\n",
        encoding="utf-8")
    try:
        (ROOT / "LICENSE").write_bytes(get(
            "https://cdn.jsdelivr.net/npm/@tabler/icons@latest/LICENSE"))
    except Exception as error:
        print("license fetch failed:", error)

    if failed:
        print("failed:", ", ".join(failed))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
