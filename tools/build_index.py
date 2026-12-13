#!/usr/bin/env python3
"""Regenerate apps.json, the index the Apps store reads.

Run from the repository root after `git add`-ing your changes:

    python tools/build_index.py

It lists every *.koplugin folder whose _meta.lua has `kapp = true`, plus the
launcher itself (kapps.koplugin, under "launcher") so the store can update it,
with the files git tracks for each and their sizes as stored in git (what
raw.githubusercontent.com serves). Commit apps.json together with the app.
"""
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KEYS = {
    "fullname": "name", "description": "description",
    "kapp_name_en": "name_en", "kapp_description_en": "description_en",
    "kapp_version": "version", "kapp_author": "author",
    "kapp_icon": "icon", "kapp_order": "order",
}


def read_meta(path):
    text = path.read_text(encoding="utf-8")
    meta = {}
    for key, value in re.findall(
            r'^\s*(\w+)\s*=\s*(\[\[.*?\]\]|"(?:[^"\\]|\\.)*"|\'[^\']*\'|[\w.]+)\s*,?',
            text, re.M | re.S):
        if value.startswith("[["):
            value = value[2:-2]
        elif value[0] in "\"'":
            value = value[1:-1]
        elif value in ("true", "false"):
            value = value == "true"
        elif re.fullmatch(r"\d+", value):
            value = int(value)
        meta[key] = value
    return meta


def git_files():
    """{path: size} of every staged file, sizes as git stores them."""
    out = subprocess.run(["git", "ls-files", "-s", "-z"], cwd=ROOT, check=True,
                         capture_output=True).stdout.decode("utf-8")
    entries = [e.split("\t", 1) for e in out.split("\0") if e]
    blobs = "\n".join(e[0].split()[1] for e in entries) + "\n"
    sizes = subprocess.run(["git", "cat-file", "--batch-check=%(objectsize)"], cwd=ROOT,
                           check=True, capture_output=True, input=blobs.encode()).stdout.split()
    return {path: int(size) for (_, path), size in zip(entries, sizes)}


def entry(folder, meta, files):
    app = {"id": folder[:-len(".koplugin")]}
    for lua_key, json_key in KEYS.items():
        if lua_key in meta:
            app[json_key] = meta[lua_key]
    app["files"] = [{"path": p[len(folder) + 1:], "size": s}
                    for p, s in sorted(files.items()) if p.startswith(folder + "/")]
    if not any(f["path"] == "_meta.lua" for f in app["files"]):
        raise SystemExit(f"{folder}: _meta.lua is not staged; run git add first")
    return app


def main():
    files = git_files()
    apps = []
    for meta_path in sorted(ROOT.glob("*.koplugin/_meta.lua")):
        meta = read_meta(meta_path)
        if meta.get("kapp") is True:
            apps.append(entry(meta_path.parent.name, meta, files))
    launcher = entry("kapps.koplugin", read_meta(ROOT / "kapps.koplugin/_meta.lua"), files)
    index = {"format": 1, "launcher": launcher, "apps": apps}
    (ROOT / "apps.json").write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n",
                                    encoding="utf-8", newline="\n")
    print(f"apps.json: {len(apps)} apps")


if __name__ == "__main__":
    main()
