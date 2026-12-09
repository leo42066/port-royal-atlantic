"""Package 10 from the verified 9.3 Windows ZIP, retaining the shipped world and engine."""
import argparse
import hashlib
from pathlib import Path
import shutil
import struct
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
BASE_ZIP = "72655e2b5266d3aab86dc86c49666d7a1a3dd2101246b427d5a1d766b8851252"
BASE_PACK = "5bc4fefd185ea8e3ae657eefad572eede8a548d56570535f8f195ebb05beab71"
NAME = "Port-Royal-Atlantic-0.6.4-playtest.10"


def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def prepare(archive, stage):
    if sha(archive) != BASE_ZIP:
        raise ValueError("Wrong Playtest 9.3 Windows ZIP")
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
        raise ValueError("Playtest 9.3 pack checksum did not match")
    patch_pack(pack)
    for src in [ROOT / "MUSIC-LICENSE.md", ROOT / "windows/MUSIC_CREDITS.txt"]:
        shutil.copy2(src,stage/src.name)
    previous = stage / "Review/Playtest9.3"
    previous.mkdir(parents=True,exist_ok=True)
    (stage / "ACCEPTANCE-9.3.txt").replace(previous / "ACCEPTANCE-9.3.txt")
    shutil.copy2(ROOT / "PLAYTEST-10.md", stage)
    (stage / "START-HERE.txt").write_text(
        "Port Royal Atlantic 0.6.4 Playtest 10 | Windows x64 | Atmosphere Forge 1.8.0\n\n"
        "Extract the full ZIP, launch PortRoyalAtlantic.exe, and choose Continue for your career.\n"
        "Keep MarineGear.zip beside the EXE. Press Tab for fishing, Esc for the journal, M for the chart or J for the cargo manifest.\n"
        "Read PLAYTEST-10.md and ACCEPTANCE-10.txt for changes and native Windows checks.\n", encoding="utf-8")
    print("Hotfix game pack", sha(pack), flush=True)


def patch_pack(pack):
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
        for suite in ("inventory_hotfix", "navigation_hud", "maritime_review", "inventory_migration", "fishing2", "fishing_economy", "morant_hotfix", "career_expansion", "voyage_two"):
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
