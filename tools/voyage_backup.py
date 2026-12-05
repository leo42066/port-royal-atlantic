"""Create or restore an independent archive of the 0.4.40 voyage baseline."""
from pathlib import Path
import argparse
import base64
import hashlib
import json
import os
import runpy
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
from urllib.request import urlopen

TAG = "v0.4.40"
COMMIT = "e636446825810ce00ff68f0b89061240729deb7b"
PACK = "2e3257d790fe8c27a01b3a0af3a5c35eb763895726b60cbf92d9cd92d5e4e3e4"
EXE = "d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562"
FORGE = "Atmosphere-Forge-1.3.0-Addon.zip"
WEATHER = "1d075f40b08636a0b2c86363803042ef9d32336316d385e8d900d0b56f526517"
REPO = "https://github.com/leo42066/port-royal-atlantic"
SCRIPT = Path(__file__).resolve()
ROOT = SCRIPT.parent.parent
START = """PORT ROYAL ATLANTIC / OFFLINE RECOVERY / 0.4.40

Keep this ZIP on a separate device. It holds the source history through
v0.4.40 and the exact weather and music inputs. See HANDOFF.md.

Install Python 3.11+, Git and the Godot 4.7.2 stable editor on the recovery
computer. Keep copies of these installers separately for offline use.
Extract this ZIP into an empty folder. In that folder, open a terminal.
On Windows run the following, supplying the editor path if needed.

py -3 voyage_backup.py restore --godot "C:\\Godot\\Godot_v4.7.2-stable_win64.exe"

With godot on PATH, simply run py -3 voyage_backup.py restore.
On Linux use python3 instead of py -3.

The script checks the archive contents, clones the editable history into
restored, and builds the game in restored/build/windows. It stops if
restored already exists. Use --out to choose a fresh directory.
The new local working branch is recovery-work. This process never pushes
changes, starts a career, or reads or overwrites personal saves.
For later rebuilds in restored, run the ordinary build script with the
--cache and --forge-from options pointing to music and the weather ZIP here.

Keep HANDOFF.md with the bundle. A copy is also on the development branch.
"""
def git(repo, *args):
    return subprocess.check_output(["git", "-C", str(repo), *map(str,args)])

def sha(file):
    with file.open("rb") as inp:
        return hashlib.file_digest(inp, "sha256").hexdigest()

def require(file, value):
    if sha(file) != value:
        raise ValueError(f"Checksum failed for {file}")

def music_from(pack, layout, dest):
    require(pack, PACK)
    dest.mkdir()
    with pack.open("rb") as src:
        src.seek(32)
        src.seek(int.from_bytes(src.read(8),"little"))
        def u():
            return int.from_bytes(src.read(4),"little")
        offsets = {}
        for _ in range(u()):
            name = src.read(u()).rstrip(b'\0').decode()
            offsets[name] = struct.unpack("<QQ16sI", src.read(36))[0]
        for name, song in layout["music"].items():
            src.seek(offsets[name]+len(bytes.fromhex(layout["header"]))+len(base64.b64decode(song["prefix"])))
            target = dest / (song["sha"]+".mp3")
            target.write_bytes(src.read(song["size"]))
            require(target, song["sha"])

def create(a):
    repo = a.repo.resolve()
    if git(repo,"rev-parse","--is-shallow-repository").strip()!=b"false":
        raise ValueError("Use a full Git clone for history recovery.")
    if git(repo,"rev-parse",TAG+"^{commit}").decode().strip()!=COMMIT:
        raise ValueError("Unexpected tag. Check the repository and fetch its tags.")
    if a.out.exists():
        raise FileExistsError(a.out)
    with tempfile.TemporaryDirectory(dir=a.out.resolve().parent) as folder:
        stage = Path(folder)
        git(repo,"bundle","create",stage/"source.bundle","refs/tags/"+TAG)
        git(repo,"bundle","verify",stage/"source.bundle")
        layout = json.loads(git(repo,"show",TAG+":release/layout.json"))
        music_from(a.pack,layout,stage/"music")
        if a.forge:
            shutil.copyfile(a.forge,stage/FORGE)
        else:
            with urlopen(REPO+"/releases/download/v0.4.35/"+FORGE,timeout=120) as src,(stage/FORGE).open("wb") as out:
                shutil.copyfileobj(src,out)
        require(stage/FORGE,WEATHER)
        shutil.copyfile(ROOT/"HANDOFF.md",stage/"HANDOFF.md")
        shutil.copyfile(SCRIPT,stage/SCRIPT.name)
        (stage/"MUSIC_CREDITS.txt").write_bytes(git(repo,"show",TAG+":windows/MUSIC_CREDITS.txt"))
        (stage/"START-HERE.txt").write_text(START,encoding="utf-8")
        files = sorted(f for f in stage.rglob("*") if f.is_file())
        manifest = {f.relative_to(stage).as_posix():sha(f) for f in files}
        with zipfile.ZipFile(a.out,"x") as z:
            z.writestr("SHA256.json",json.dumps(manifest,indent=2))
            for f in files:
                z.write(f, f.relative_to(stage))
    print("Archive SHA256",sha(a.out))

def deny_net(event,args):
    if event in ("socket.connect","socket.getaddrinfo","urllib.Request"):
        raise RuntimeError("Network request blocked during recovery.")

def restore(a):
    kit = SCRIPT.parent
    sys.addaudithook(deny_net)
    for file, value in json.loads((kit/"SHA256.json").read_text(encoding="utf-8")).items():
        path = (kit/file).resolve()
        if not path.is_relative_to(kit):
            raise ValueError("Invalid manifest path.")
        require(path, value)
    require(kit/FORGE, WEATHER)
    work = a.out.resolve()
    if work.exists():
        raise FileExistsError(work)
    os.environ["GIT_ALLOW_PROTOCOL"]="file"
    git(kit,"init",work)
    git(work,"bundle","verify",kit/"source.bundle")
    git(work,"fetch",kit/"source.bundle",f"refs/tags/{TAG}:refs/tags/{TAG}")
    if git(work,"rev-parse",TAG+"^{commit}").decode().strip()!=COMMIT:
        raise ValueError("Unexpected baseline")
    git(work,"switch","-c","recovery-work",COMMIT)
    script = work/"tools/build.py"
    sys.argv = [str(script),"--forge-from",str(kit/FORGE),"--cache",str(kit/"music"),"--godot",a.godot]
    sys.path.insert(0,str(script.parent))
    runpy.run_path(str(script),run_name="__main__")
    out = work/"build/windows"
    require(out/"PortRoyalAtlantic.exe", EXE)
    value = sha(out/"PortRoyalAtlantic.pck")
    print("Restored game pack SHA256",value)
    if value != PACK:
        print("Pack differs from release bytes. Inspect generated imports and run QA before using it.")
        return 2
    print("Game pack and engine match the released Windows binaries.")
    return 0

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    sub=parser.add_subparsers(dest="mode",required=True)
    p=sub.add_parser("create")
    p.add_argument("--repo",type=Path,default=ROOT)
    p.add_argument("--pack",type=Path,required=True)
    p.add_argument("--forge",type=Path)
    p.add_argument("--out",type=Path,default=Path("Port-Royal-Atlantic-0.4.40-Recovery.zip"))
    p=sub.add_parser("restore")
    p.add_argument("--out",type=Path,default=Path("restored"))
    p.add_argument("--godot",default="godot")
    a=parser.parse_args()
    sys.exit(create(a) if a.mode=="create" else restore(a))
