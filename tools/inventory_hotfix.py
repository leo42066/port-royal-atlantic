"""Package 9 from the verified 8.2 Windows ZIP, retaining the shipped world and engine."""
import argparse
import hashlib
from pathlib import Path
import shutil
import struct
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
BASE_ZIP = "c6079f2c93ab222cc3a34c741d8d9ff6f5461c545f984f24d4bbeecaddcd3b2a"
BASE_PACK = "bc56824207af240e22567e9bcfef0a21c99d84a3201c9ef8d75f878e3bf63799"
NAME = "Port-Royal-Atlantic-0.6.4-playtest.9"


def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def prepare(archive, stage):
    if sha(archive) != BASE_ZIP:
        raise ValueError("Wrong Playtest 8.2 Windows ZIP")
    stage.mkdir(parents=True, exist_ok=True)
    with ZipFile(archive) as z:
        for member in z.infolist():
            pieces = Path(member.filename).parts
            if member.is_dir() or len(pieces) < 2:
                continue
            target = stage.joinpath(*pieces[1:])
            if not target.resolve().is_relative_to(stage.resolve()):
                raise ValueError("Invalid archive path")
            target.parent.mkdir(parents=True, exist_ok=True)
            with z.open(member) as source, target.open("wb") as dest:
                shutil.copyfileobj(source, dest, 1024 * 1024)
    pack = stage / "PortRoyalAtlantic.pck"
    if sha(pack) != BASE_PACK:
        raise ValueError("Playtest 8.2 pack checksum did not match")
    # Unmodified entries continue to reference the same bytes at the same offsets.
    # Rebuild the directory in the unpublished staging copy before creating a ZIP.
    with pack.open("r+b") as f:
        f.seek(24)
        base, directory = struct.unpack("<QQ", f.read(16))
        f.seek(directory)
        count, = struct.unpack("<I", f.read(4))
        entries = {}
        for _ in range(count):
            size, = struct.unpack("<I", f.read(4))
            name = f.read(size).rstrip(b"\0").decode()
            entries[name] = f.read(36)
        f.seek(directory)
        files = {name: ROOT / "game" / name for name in
                 (ROOT / "release/inventory-hotfix-paths.txt").read_text().splitlines()}
        for suite in ("inventory_hotfix", "inventory_migration", "angling", "fish_market_awards",
                      "career_systems", "loose_gear", "voyage_two", "ship_lanterns", "morant_hotfix",
                      "ground_tackle_inspection", "sea_strike_audio", "extended_watch", "career_expansion"):
            files[f"review/hotfix_tests/{suite}.gd"] = ROOT / "qa" / (suite + ".gd")
        for name, file in files.items():
            data = file.read_bytes()
            entries.pop(name + ".remap", None)
            if name.endswith(".gd"):
                entries.pop(name + "c", None)
            if name == "project.godot":
                entries.pop("project.binary", None)
            entries[name] = struct.pack("<QQ16sI", f.tell()-base, len(data), hashlib.md5(data).digest(), 0)
            f.write(data)
            f.write(bytes(-len(data) % 16))
        directory = f.tell()
        f.write(struct.pack("<I", len(entries)))
        for name, entry in sorted(entries.items()):
            key = name.encode()
            key += bytes(-len(key) % 4)
            f.write(struct.pack("<I", len(key)) + key + entry)
        f.truncate()
        f.seek(32)
        f.write(struct.pack("<Q", directory))
    previous = stage / "Review/Playtest8.2"
    previous.mkdir(exist_ok=True)
    (stage / "ACCEPTANCE-8.2.txt").replace(previous / "ACCEPTANCE-8.2.txt")
    for name in ("PLAYTEST-9.md", "FISHING-GUIDE.md"):
        shutil.copy2(ROOT / name, stage)
    shutil.copytree(ROOT / "reviews/playtest-9", stage / "Review/Career", dirs_exist_ok=True)
    (stage / "START-HERE.txt").write_text(
        "Port Royal Atlantic 0.6.4 Playtest 9 | Windows x64 | Atmosphere Forge 1.8.0\n\n"
        "Extract the full ZIP and run PortRoyalAtlantic.exe. Choose Continue to load your career.\n"
        "Read PLAYTEST-9.md for controls and changes, FISHING-GUIDE.md for fishing, "
        "and ACCEPTANCE-9.txt for the native Windows checks.\n", encoding="utf-8")
    print("Hotfix game pack",sha(pack),flush=True)


def package(stage, archive):
    with ZipFile(archive, "w", ZIP_DEFLATED, compresslevel=5) as z:
        for p in sorted(stage.rglob("*")):
            if p.is_file():
                z.write(p, NAME+"/"+p.relative_to(stage).as_posix())
    print("Windows ZIP",sha(archive),flush=True)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["prepare","package"])
    parser.add_argument("stage",type=Path)
    parser.add_argument("archive",type=Path)
    args=parser.parse_args()
    if args.action=="prepare":
        prepare(args.archive,args.stage)
    else:
        package(args.stage,args.archive)
