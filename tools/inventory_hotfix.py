"""Package 11 from the verified 10 Windows ZIP, retaining the shipped world and engine."""
import argparse
import hashlib
from pathlib import Path
import shutil
import struct
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
BASE_ZIP = "6e2e105980c48339d3a6f4fdac1823fd08dffd14ef44784283eadc2342b3b3a6"
BASE_PACK = "57cee24cd486edb3118fba76f36b2ffe53b77d6ad06737f1cf8e4b123e9f79c2"
NAME = "Port-Royal-Atlantic-0.6.4-playtest.11"


def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def prepare(archive, stage):
    if sha(archive) != BASE_ZIP:
        raise ValueError("Wrong Playtest 10 Windows ZIP")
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
        raise ValueError("Playtest 10 pack checksum did not match")
    patch_pack(pack)
    for src in [ROOT / "MUSIC-LICENSE.md", ROOT / "windows/MUSIC_CREDITS.txt"]:
        shutil.copy2(src,stage/src.name)
    previous = stage / "Review/Playtest10"
    previous.mkdir(parents=True,exist_ok=True)
    (stage / "ACCEPTANCE-10.txt").replace(previous / "ACCEPTANCE-10.txt")
    shutil.copy2(ROOT / "PLAYTEST-11.md", stage)
    (stage / "START-HERE.txt").write_text(
        "Port Royal Atlantic 0.6.4 Playtest 11 | Windows x64 | Atmosphere Forge 1.8.0\n\n"
        "Extract the full ZIP, launch PortRoyalAtlantic.exe, and choose Continue for your career.\n"
        "Keep MarineGear.zip beside the EXE. Press Tab for fishing, Esc for the journal, M for the chart or J for the cargo manifest.\n"
        "Read PLAYTEST-11.md and ACCEPTANCE-11.txt for changes and native Windows checks.\n", encoding="utf-8")
    print("Hotfix game pack", sha(pack), flush=True)


def merge_ids(previous, current):
    # Godot stores count, then (uint64 id, uint32 path length, UTF-8 resource path).
    def rows(raw):
        offset=4
        for _ in range(struct.unpack_from("<I",raw)[0]):
            uid,length=struct.unpack_from("<QI",raw,offset)
            offset+=12
            yield uid,raw[offset:offset+length]
            offset+=length
        assert offset==len(raw)
    table=dict(rows(previous))
    for uid,path in rows(current):
        if path.startswith((b"res://Textures/",b"res://art/")):
            if uid in table and table[uid]!=path:raise ValueError("Conflicting fleet resource UID")
            table[uid]=path
    return struct.pack("<I",len(table))+b"".join(struct.pack("<QI",i,len(p))+p for i,p in table.items())


def compact_live(f, out, base, entries, fleet_scenes=()):
    """Pack only current directory entries and alias exact duplicates.

    Use a separate staging file because some paths already share offsets.
    Verify every path by SHA-256 before writing the final PCK directory.
    """
    def offset(record):
        return struct.unpack_from("<Q", record)[0]

    source_end = f.tell()
    f.seek(0)
    out.write(f.read(base))
    write_at = base
    seen = {}
    expected = {}
    scene_savings = 0
    for path, entry in sorted(entries.items(), key=lambda pair: offset(pair[1])):
        old, length, _, flags = struct.unpack("<QQ16sI", entry)
        if flags or base + old + length > source_end:
            raise ValueError("Unexpected source pack layout for " + path)
        f.seek(base + old)
        data = f.read(length)
        if len(data) != length:
            raise ValueError("Truncated resource " + path)
        # Reblock older imported scenes too. Never touch recordings, textures
        # or the already-verified fleet scene hashes. Keep every scene path.
        if (path.startswith(".godot/imported/") and path.endswith(".scn")
                and path not in fleet_scenes and length >= 4000
                and data.startswith(b"RSCC\x02\x00\x00\x00")):
            from compact_fleet import reblock
            packed = reblock(data, block=2*1024*1024, level=18)
            if len(packed) < length:
                scene_savings += length - len(packed)
                data = packed
                length = len(data)
                entry = struct.pack("<QQ16sI", old, length, hashlib.md5(data).digest(), flags)
        key = (length, hashlib.sha256(data).digest())
        expected[path] = key
        if key not in seen:
            seen[key] = write_at - base
            out.write(data)
            out.write(bytes(-length % 16))
            write_at = out.tell()
        entries[path] = struct.pack("<Q", seen[key]) + entry[8:]
    for path, entry in entries.items():
        length, digest = expected[path]
        out.seek(base + offset(entry))
        if hashlib.sha256(out.read(length)).digest() != digest:
            raise ValueError("Changed resource " + path)
    print("Lossless block savings on prior scenes", scene_savings, flush=True)
    print("Verified", len(entries), "live resources, saved", source_end-write_at, "bytes", flush=True)
    return write_at


def patch_pack(pack, fleet=None):
    target = pack.with_suffix(".compact")
    with pack.open("r+b") as f, ZipFile(fleet or ROOT / "fleet-runtime.zip") as art:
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
                 (ROOT / "release/open-holds.txt").read_text().splitlines()}
        for suite in ("cargo", "hold_watch", "fleet_holds", "inventory_hotfix", "navigation_hud", "maritime_review", "inventory_migration", "fishing2", "fishing_economy", "morant_hotfix", "career_expansion", "voyage_two"):
            files[f"review/hotfix_tests/{suite}.gd"] = ROOT / "qa" / (suite + ".gd")
        if sum(n.endswith(".scn") for n in art.namelist()) != 48:
            raise ValueError("Incomplete fleet")
        ids=".godot/uid_cache.bin"
        old_offset,length=struct.unpack("<QQ",entries[ids][:16])
        f.seek(base+old_offset)
        merged=merge_ids(f.read(length),art.read(ids))
        f.seek(directory)
        for name in list(files) + art.namelist():
            data = files[name].read_bytes() if name in files else art.read(name)
            if name==ids:data=merged
            entries.pop(name + ".remap", None)
            if name.endswith(".gd"):
                entries.pop(name + "c", None)
            if name == "project.godot":
                entries.pop("project.binary", None)
            entries[name] = struct.pack("<QQ16sI", f.tell()-base, len(data), hashlib.md5(data).digest(), 0)
            f.write(data)
            f.write(bytes(-len(data) % 16))
        with target.open("w+b") as out:
            directory = compact_live(f, out, base, entries, set(art.namelist()))
            out.seek(directory)
            out.write(struct.pack("<I", len(entries)))
            for name, entry in sorted(entries.items()):
                key = name.encode()
                key += bytes(-len(key) % 4)
                out.write(struct.pack("<I", len(key)) + key + entry)
            out.seek(32)
            out.write(struct.pack("<Q", directory))
    target.replace(pack)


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
