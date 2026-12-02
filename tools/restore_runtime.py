"""Restore imported game assets and the original release tags from this checkout."""

import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PACK_SHA256 = "a91c56799a8be9d2c1b21dae071af3cb9b48c76140cfee945953225cbf512e11"
RELEASE = "6b30a3260cebd6c358dc3e9090e6827981856ebb"
TAGS = {
    "v0.4.28": "d6eb3b395ad6990954855757ac7ccd234ec6cdd6",
    "v0.4.29": "c8ef7aa64bc75287448056c71cfb2c21f3285b0e",
}

def git(*args, **kwargs):
    return subprocess.run(["git", "-c", "core.autocrlf=false", *map(str, args)],
                          cwd=ROOT, check=True, **kwargs)

def restore():
    dest = ROOT / "runtime"
    if (dest / "windows/godot-template.zip").is_file():
        return
    if not shutil.which("git"):
        raise SystemExit("Install Git, then rerun the build to restore the game assets.")
    parts = sorted((ROOT / "release/asset-pack").glob("part-*.bin"))
    if len(parts) != 81:
        raise SystemExit("The asset pack is incomplete. Extract or clone the entire repository.")
    cache = ROOT / ".cache"
    cache.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="restore-", dir=cache) as temporary:
        work = Path(temporary)
        bundle = work / "game.bundle"
        digest = hashlib.sha256()
        with bundle.open("wb") as output:
            for part in parts:
                with part.open("rb") as source:
                    while data := source.read(1024*1024):
                        digest.update(data)
                        output.write(data)
        if digest.hexdigest() != PACK_SHA256:
            raise ValueError("Game asset checksum mismatch. Restore release/asset-pack from Git.")
        if (ROOT / ".git").exists():
            repo = ROOT
        else:
            repo = work / "original"
            git("init", "--quiet", "--bare", repo)
        refs = ["refs/tags/" + tag + ":refs/port-royal/releases/" + tag for tag in TAGS]
        git("-C", repo, "fetch", "--quiet", "--no-tags", bundle, *refs)
        for tag, expected in TAGS.items():
            stored = git("-C", repo, "rev-parse", "refs/port-royal/releases/"+tag,
                         capture_output=True, text=True).stdout.strip()
            if stored != expected:
                raise ValueError("Unexpected release tag: " + tag)
            present = subprocess.run(["git","-C",str(repo),"show-ref","--verify","--quiet","refs/tags/"+tag])
            if present.returncode == 1:
                git("-C", repo, "update-ref", "refs/tags/"+tag, expected, "0"*40)
            else:
                present.check_returncode()
        git_dir = git("-C", repo, "rev-parse", "--absolute-git-dir",
                      capture_output=True, text=True).stdout.strip()
        export = work / "export"
        export.mkdir()
        git("--git-dir="+git_dir,"--work-tree="+str(export),"restore","--source="+RELEASE,
            "--worktree","--","runtime")
        if dest.exists():
            raise SystemExit("An incomplete runtime/ directory already exists. Move it aside, then rerun the build.")
        os.rename(export / "runtime", dest)
    print("Restored game assets and verified v0.4.28 and v0.4.29.")

if __name__ == "__main__":
    restore()
