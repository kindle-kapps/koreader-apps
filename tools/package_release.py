"""Build KApps distribution ZIPs from the committed index and files."""
import argparse
import io
import json
import re
import subprocess
from pathlib import Path, PurePosixPath
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
DOCS = ("LICENSE", "README.md", "README.es.md")
SCRIPTS = ("KApps-PC.ps1", "kapps-pc.sh")


def package(source, output, apps, pc):
    entries = {name: name for name in DOCS}
    for app in apps:
        folder = app["id"] + ".koplugin"
        for item in app["files"]:
            name = folder + "/" + item["path"]
            if source.getinfo(name).file_size != item["size"]:
                raise ValueError(f"Stale apps.json entry for {name}")
            entries["koreader/plugins/" + name] = name
    if pc:
        for name in SCRIPTS:
            entries["PC/" + name] = "tools/" + name

    with ZipFile(output, "w") as archive:
        for dest, name in entries.items():
            if ".." in PurePosixPath(dest).parts or "\\" in dest:
                raise ValueError(f"Unsafe archive path {dest}")
            info = ZipInfo(dest, source.getinfo(name).date_time)
            info.create_system = 3
            info.external_attr = (0o100755 if dest == "PC/kapps-pc.sh" else 0o100644) << 16
            archive.writestr(info, source.read(name), compress_type=ZIP_DEFLATED)

    with ZipFile(output) as archive:
        if archive.testzip() is not None or set(archive.namelist()) != entries.keys():
            raise ValueError(f"Invalid ZIP {output}")
        if pc and not archive.getinfo("PC/kapps-pc.sh").external_attr >> 16 & 0o111:
            raise ValueError("Missing executable bit")
        if apps:
            archive.getinfo("koreader/plugins/kapps.koplugin/main.lua")
    print(f"{output.name}: {len(entries)} files")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", args.tag):
        parser.error("Expected vX.Y.Z")
    args.output.mkdir(parents=True, exist_ok=True)
    prefix = "KApps-" + args.tag[1:]
    # Use Git's LF bytes even when local checkouts convert Lua files to CRLF.
    data = subprocess.check_output(
        ["git", "-c", "core.autocrlf=false", "archive", "--format=zip", "HEAD",
         *DOCS, "apps.json", "*.koplugin/*", *("tools/" + s for s in SCRIPTS)], cwd=ROOT)
    with ZipFile(io.BytesIO(data)) as source:
        index = json.loads(source.read("apps.json"))
        launcher = index["launcher"]
        package(source, args.output / f"{prefix}-Launcher.zip", [launcher], False)
        package(source, args.output / f"{prefix}-Full.zip", [launcher, *index["apps"]], True)
        package(source, args.output / f"{prefix}-PC.zip", [], True)


if __name__ == "__main__":
    main()
