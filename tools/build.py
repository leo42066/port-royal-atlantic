"""Build the Windows game with Python 3.11+ and zstandard==0.25.0 from the checked-out release assets."""
from __future__ import annotations

import argparse
import base64
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import tempfile
from urllib.request import Request, urlopen
from zipfile import ZipFile

import forge_pack
import forge_runtime

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
LAYOUT = json.loads((ROOT / "release/layout.json").read_text(encoding="utf-8"))


def digest(path, algorithm="sha256"):
    with path.open("rb") as source:
        return hashlib.file_digest(source, algorithm).hexdigest()


def prepare_music(cache, existing_pack):
    cache.mkdir(parents=True, exist_ok=True)
    songs = LAYOUT["music"]
    offsets = {}
    position = len(bytes.fromhex(LAYOUT["header"]))
    for name, file, _ in LAYOUT["blobs"]:
        if file:
            # Offsets must be from the pristine pack, even when local game files change.
            size = LAYOUT["sizes"][name]
        else:
            song = songs[name]
            prefix = base64.b64decode(song["prefix"])
            offsets[name] = position + len(prefix)
            size = len(prefix) + song["size"] + len(base64.b64decode(song["suffix"]))
        position += size + (-size % 16)
    if existing_pack and digest(existing_pack) != LAYOUT["gamepack_sha256"]:
        raise ValueError("The music source must be the original 0.4.28 PortRoyalAtlantic.pck.")

    def acquire(item):
        name, song = item
        file = cache / (song["sha"] + ".mp3")
        if file.exists() and digest(file) == song["sha"]:
            return
        print("Restoring " + song["title"], flush=True)
        if existing_pack:
            with existing_pack.open("rb") as source:
                source.seek(offsets[name])
                data = source.read(song["size"])
        else:
            request = Request(song["url"], headers={"Accept": "*/*", "User-Agent": "Port Royal Atlantic/0.4.28 (soundtrack setup)"})
            with urlopen(request, timeout=120) as response:
                data = response.read(song["size"] + 1)
        if len(data) != song["size"] or hashlib.sha256(data).hexdigest() != song["sha"]:
            raise ValueError("Recording checksum mismatch: " + song["title"])
        with tempfile.NamedTemporaryFile(dir=cache, delete=False) as tmp:
            tmp.write(data)
        os.replace(tmp.name, file)

    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(acquire, songs.items()))


def write_pack(target, cache, weather_files, night_watch):
    sources = LAYOUT["sources"]
    present = {p.relative_to(GAME).as_posix(): p for p in GAME.rglob("*") if p.is_file() and not any(part.startswith(".") for part in p.relative_to(GAME).parts) and p.suffix != ".uid"}
    if not (GAME / "globe/buildings.json").exists():
        raise ValueError('Prepare global chart and regional buildings with bash tools/world_build.sh. See WORLD.md.')
    project = ROOT / '.cache/global/kit/project'
    if not project.exists():raise ValueError('Missing waterfront source. Run tools/world_build.sh.')
    import re
    refs=[]
    for prop in (project/'addons').rglob('*.import'):
        match=re.search(r'uid="(uid://[^"]+)"', prop.read_text())
        if match: refs.append([match[1],"res://"+prop.with_suffix("").relative_to(project).as_posix()])
    ids=GAME/'globe/kit_ids.json'
    ids.write_text(json.dumps(refs))
    present['globe/kit_ids.json']=ids
    for folder in [project/'addons',project/'.godot/imported']:
        for file in folder.rglob('*'):
            if file.is_file() and file.suffix not in ('.md5','.uid') and not Path(str(file)+'.import').exists():
                present[file.relative_to(project).as_posix()]=file
    present.update(weather_files)
    for p in (GAME / "addons/atmosphere_forge").rglob("*"):
        if p.is_file() and p.suffix in (".gd", ".comp", ".gdshader", ".inc", ".gdshaderinc", ".wav"):
            present[p.relative_to(GAME).as_posix()]=p
    present.update(night_watch)
    changed = {name for name, p in present.items() if name not in sources or digest(p) != sources[name]}
    missing = sources.keys() - present.keys()
    if "project.godot" in missing:
        raise ValueError("game/project.godot is missing")
    entries = dict(LAYOUT["entries"])
    # An edited source takes precedence over the release's imported/compiled form.
    for name in sorted(changed | missing):
        entries.pop(name, None)
        entries.pop(name + ".remap", None)
        if name.endswith(".gd"):
            entries.pop(name + "c", None)
        if name == "project.godot":
            entries.pop("project.binary", None)
    used = {index for index, _ in entries.values()}
    base_header = bytes.fromhex(LAYOUT["header"])
    records = {}
    def append(data):
        start = target.tell() - len(base_header)
        target.write(data)
        target.write(bytes(-len(data) % 16))
        return start, len(data), hashlib.md5(data).digest()

    target.write(base_header)
    for index, (name, file, checksum) in enumerate(LAYOUT["blobs"]):
        if index not in used:
            continue
        if file is None:
            song = LAYOUT["music"][name]
            data = base64.b64decode(song["prefix"]) + (cache / (song["sha"] + ".mp3")).read_bytes() + base64.b64decode(song["suffix"])
        else:
            data = (ROOT / file).read_bytes()
        records[index] = append(data)
    for name in sorted(changed):
        index = len(LAYOUT["blobs"]) + len(records)
        entries[name] = (index, 0)
        records[index] = append(present[name].read_bytes())
    directory = target.tell()
    target.write(struct.pack("<I", len(entries)))
    for name, (index, flags) in sorted(entries.items()):
        key = name.encode()
        key += bytes(-len(key) % 4)
        target.write(struct.pack("<I", len(key)) + key + struct.pack("<QQ16sI", *records[index], flags))
    target.seek(32)
    target.write(struct.pack("<Q", directory))
    return len(changed) + len(missing)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT / "build/windows")
    parser.add_argument("--cache", type=Path, default=ROOT / ".cache/music")
    parser.add_argument("--music-from", type=Path, help="Read the recordings from an existing 0.4.28 pack.")
    parser.add_argument("--forge-from", type=Path, help="Use a local copy of the pinned Atmosphere Forge 1.4.0 ZIP.")
    parser.add_argument("--forge-kit", type=Path, help="Confirmed cumulative 1.8.0 developer kit for local builds.")
    parser.add_argument("--forge-runtime", type=Path, help="Publisher addon archive; set PRA_FORGE_180_SHA256 for its exact bytes.")
    parser.add_argument("--godot", default="godot", help="Godot 4.7.2 stable executable for texture imports.")
    parser.add_argument("--fleet",type=Path,default=ROOT/"fleet-runtime.zip",help="Output from tools/fleet_import.py")
    parser.add_argument("--marine-gear",type=Path,default=ROOT/"MarineGear.zip",help="Approved Fishing 2.0 game archive")
    args = parser.parse_args()
    if not args.fleet.is_file() or not args.marine_gear.is_file():
        parser.error("Provide --fleet and --marine-gear so a clean build cannot silently keep the old fleet.")
    runtime_stage, night_watch = forge_runtime.prepare(ROOT, args.forge_kit, args.forge_runtime)
    weather_files = forge_pack.prepare(ROOT, args.forge_from, args.godot)
    out = args.out.resolve()
    if out == ROOT or out in ROOT.parents or out.is_relative_to(GAME) or out.is_relative_to(ROOT / "runtime"):
        parser.error("Choose a separate output directory.")
    prepare_music(args.cache, args.music_from)
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out) as staging:
        stage = Path(staging)
        pack = stage / "PortRoyalAtlantic.pck"
        with pack.open("wb") as stream:
            changes = write_pack(stream, args.cache, weather_files, night_watch)
        if not changes and digest(pack) != LAYOUT["gamepack_sha256"]:
            raise ValueError("Baseline game pack checksum mismatch; check Git status for edited runtime assets.")
        from inventory_hotfix import patch_pack
        patch_pack(pack,args.fleet)
        shutil.copy2(args.marine_gear,stage/"MarineGear.zip")
        with ZipFile(ROOT / "runtime/windows/godot-template.zip") as template:
            (stage / "PortRoyalAtlantic.exe").write_bytes(template.read("PortRoyalAtlantic.exe"))
        shutil.copytree(ROOT / "windows", stage, dirs_exist_ok=True)
        notices = stage / "Licenses" / "Atmosphere-Forge"
        notices.mkdir(parents=True, exist_ok=True)
        for name in ["CREDITS.md", "Godot-Licenses.txt"]:
            shutil.copyfile(weather_files["addons/atmosphere_forge/" + name], notices / name)
        for path in stage.rglob("*"):
            if path.is_file():
                dest = out / path.relative_to(stage)
                dest.parent.mkdir(parents=True, exist_ok=True)
                os.replace(path, dest)
    runtime_stage.cleanup()
    print(f"Built {out / 'PortRoyalAtlantic.exe'} ({changes} updated source paths).")


if __name__ == "__main__":
    main()
