"""Package 8.1 from the verified 8.0 Windows ZIP, retaining the shipped world and engine."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import shutil
import struct
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
BASE_ZIP = "7c359e67169e3a3805b8c08645bbaf83ceb7569999ab656693c5f6d637f67781"
BASE_PACK = "041cd327c3215becd0914c4aaef57b178b2a161b1136f9a9a52a6a8f9875f87c"
NAME = "Port-Royal-Atlantic-0.6.4-playtest.8.1"


def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def prepare(archive, stage):
    if sha(archive) != BASE_ZIP:
        raise ValueError("Wrong Playtest 8 Windows ZIP")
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
        raise ValueError("Playtest 8 pack checksum did not match")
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
                      "career_systems", "loose_gear", "voyage_two", "ship_lanterns"):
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
    old = stage / "Review/Playtest8"
    old.mkdir(exist_ok=True)
    for name in ("WORLD-TESTS.txt", "SHA256SUMS.txt", "FORGE-ACCEPTANCE.txt"):
        file = stage / name
        if file.exists():
            file.replace(old / name)
    (stage / "START-HERE.txt").write_text(
        "Port Royal Atlantic 0.6.4 Playtest 8.1 | Windows x64 | Atmosphere Forge 1.8.0\n\n"
        "Extract the entire ZIP into a new folder. Launch PortRoyalAtlantic.exe, "
        "then choose Continue to resume your career. Keep the EXE and PCK together.\n\n"
        "PLAYTEST-8.1.md includes the changelog, inventory controls and save migration details. "
        "ACCEPTANCE-8.1.txt records this release's Windows checks. "
        "Review/Hotfix contains the fishing balance table and approved icon comparison.\n",
        encoding="utf-8",
    )
    shutil.copy2(ROOT / "PLAYTEST-8.1.md", stage)
    shutil.copytree(ROOT / "reviews/inventory-hotfix", stage / "Review/Hotfix", dirs_exist_ok=True)
    # Retain legacy rows used by earlier careers and update only current species.
    fish = stage / "Review/Economy/Fish.csv"
    with fish.open(encoding="utf-8-sig",newline="") as source:
        prices = list(csv.reader(source))
    base_prices=json.loads((ROOT/"game/career/trial_balance.json").read_text())["fish_base_silver"]
    for row in prices[1:]:
        if row[1]=="Current":
            b=base_prices[row[0]]
            row[2:4]=[str(b),str(b+2)]
    with fish.open("w",encoding="utf-8",newline="") as output:
        csv.writer(output).writerows(prices)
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
