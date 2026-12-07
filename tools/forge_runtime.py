"""Install only the Port Royal runtime paths pinned for the Forge 1.8.0 build."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from urllib.parse import urlparse
from urllib.request import urlopen
from zipfile import ZipFile

KIT_SHA256 = "f4fd19b6e4df3e2e2ab6b5e692875f6065ada4734017f2574d8a4bd469550bda"


def checksum(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def prepare(root, kit=None, archive=None):
    if kit and archive:
        raise ValueError("Select one Forge 1.8.0 input.")
    if not kit and os.environ.get("PRA_FORGE_KIT"):
        kit = Path(os.environ["PRA_FORGE_KIT"])
    digest = KIT_SHA256 if kit else os.environ.get("PRA_FORGE_180_SHA256", "").lower()
    if not re.fullmatch(r"[0-9a-f]{64}", digest):
        raise ValueError("The Forge 1.8 runtime requires the SHA-256 of the publisher's exact addon archive. Use --forge-kit for an owner build.")
    cache = root / ".cache" / "forge18"
    cache.mkdir(parents=True, exist_ok=True)
    source = Path(kit or archive or cache / (digest + ".zip"))
    if not source.exists() and not (kit or archive):
        url = os.environ.get("PRA_FORGE_180_URL", "")
        if urlparse(url).scheme != "https":
            raise ValueError("Set PRA_FORGE_180_URL to the authorized addon archive.")
        with tempfile.TemporaryDirectory(dir=cache) as download:
            temp = Path(download) / "runtime.zip"
            with urlopen(url, timeout=120) as remote, temp.open("wb") as output:
                shutil.copyfileobj(remote, output)
            if checksum(temp) != digest:
                raise ValueError("Downloaded Forge 1.8.0 archive checksum mismatch.")
            os.replace(temp, source)
    if checksum(source) != digest:
        raise ValueError("Selected Forge 1.8.0 archive checksum mismatch.")
    patches = root / "release" / "forge18"
    manifest = json.loads((patches / "files.json").read_text())
    prefix = "AtmosphereForge/" if kit else ""
    # Each build receives a private staging directory, even for simultaneous exports.
    stage = tempfile.TemporaryDirectory(dir=cache)
    try:
        base = Path(stage.name)
        files = {}
        with ZipFile(source) as bundle:
            if prefix + "voyage/data/chart.json" not in bundle.namelist():
                raise ValueError("Expected an addon archive with voyage/data and addons/atmosphere_forge.")
            for name, record in manifest.items():
                content = bundle.read(prefix + name)
                if hashlib.sha256(content).hexdigest() != record["input_sha256"]:
                    raise ValueError("Unexpected Forge runtime resource: " + name)
                path = base / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(content)
                if "host_patch" in record:
                    subprocess.run(
                        ["git", "apply", "--whitespace=nowarn", str(patches / record["host_patch"])],
                        cwd=base, check=True,
                        env={**os.environ, "GIT_CEILING_DIRECTORIES": str(base.parent)},
                    )
                if checksum(path) != record["sha256"]:
                    raise ValueError("Host integration checksum mismatch: " + name)
                files[name] = path
        return stage, files
    except Exception:
        stage.cleanup()
        raise
