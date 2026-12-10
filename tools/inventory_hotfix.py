"""Package 13 from the verified 12 Windows ZIP, retaining the shipped world and engine."""
import argparse
import hashlib
from pathlib import Path
import shutil
import struct
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
BASE_ZIP = "a9bdfc8bc37ecdea93347b51da5468a59135ebe28caa9f63a87ec540d8d306e1"
BASE_PACK = "21cc93b5e5d3c61f61b9c5ec929a3ce2da8b1bdf32156a44fc80e69d210bf899"
NAME = "Port-Royal-Atlantic-0.6.4-playtest.13"


def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def prepare(archive, stage):
    if sha(archive) != BASE_ZIP:
        raise ValueError("Wrong Playtest 12 Windows ZIP")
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
        raise ValueError("Playtest 12 pack checksum did not match")
    patch_pack(pack)
    for src in [ROOT / "MUSIC-LICENSE.md", ROOT / "windows/MUSIC_CREDITS.txt"]:
        shutil.copy2(src,stage/src.name)
    previous = stage / "Review/Playtest12"
    previous.mkdir(parents=True,exist_ok=True)
    (stage / "ACCEPTANCE-12.txt").replace(previous / "ACCEPTANCE-12.txt")
    shutil.copy2(ROOT / "PLAYTEST-13.md", stage)
    (stage / "START-HERE.txt").write_text(
        "Port Royal Atlantic 0.6.4 Playtest 13 | Windows x64 | Atmosphere Forge 1.8.0\n\n"
        "Extract the full ZIP, launch PortRoyalAtlantic.exe, and choose Continue for your career.\n"
        "Keep MarineGear.zip beside the EXE. Press Tab for fishing, Esc for the journal, M for the chart or J for the cargo manifest.\n"
        "Read PLAYTEST-13.md and ACCEPTANCE-13.txt for changes and native Windows checks.\n", encoding="utf-8")
    print("Hotfix game pack", sha(pack), flush=True)


def patch_pack(pack):
    files = {name:ROOT / "game" / name for name in (
        "project.godot", "voyage.gd", "career/fisheries.gd", "fishing/gear.gd", "fishing/outfitter.gd",
        "fishing/casting.gd", "fishing/stream.gd", "fishing/tackle.gd", "fishing/display.gd", "fishing/grip.gd", "fishing/angler.gd", "fishing/float_watch.gd",
        "personal_inventory.gd", "galley/station.gd", "ui/preferences.gd")}
    for suite in ("fish_controls","fishing2","morant_hotfix","inventory_hotfix","cargo"):
        files[f"review/hotfix_tests/{suite}.gd"] = ROOT / "qa" / (suite+".gd")
    # Keep all engine imports, UIDs and scene offsets in the verified fleet pack.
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
        for name,path in files.items():
            data = path.read_bytes()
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
        for name,path in files.items():
            offset,length = struct.unpack("<QQ",entries[name][:16])
            f.seek(base+offset)
            if f.read(length) != path.read_bytes():
                raise ValueError("PCK mismatch for "+name)


def package(stage, archive):
    with ZipFile(archive, "w", ZIP_DEFLATED, compresslevel=8) as z:
        for p in sorted(stage.rglob("*")):
            if p.is_file():
                z.write(p, NAME+"/"+p.relative_to(stage).as_posix())
    print("Windows ZIP",sha(archive),"bytes",archive.stat().st_size,flush=True)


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
