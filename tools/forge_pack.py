"""Restore the pinned weather add-on and generate Godot's native texture imports."""
import hashlib
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from urllib.request import urlopen
from zipfile import ZipFile

ARCHIVE = "Atmosphere-Forge-1.4.0-World-Addon.zip"
SHA = "377ca96142e4480cea5f96694c207c2b8f06dea9447001068787ae7c5a32be01"
URL = "https://github.com/leo42066/port-royal-atlantic/releases/download/v0.5.1/" + ARCHIVE
CLASS_CACHE = ".godot/global_script_class_cache.cfg"


def prepare(root, archive=None, godot="godot"):
    cache = root / ".cache/forge"
    cache.mkdir(parents=True, exist_ok=True)
    archive = archive or cache / ARCHIVE
    if not archive.is_file():
        with tempfile.NamedTemporaryFile(dir=cache, delete=False) as temp:
            download = Path(temp.name)
        try:
            with urlopen(URL, timeout=120) as remote, download.open("wb") as output:
                shutil.copyfileobj(remote, output)
            if hashlib.sha256(download.read_bytes()).hexdigest() != SHA:
                raise ValueError("Weather download checksum mismatch")
            download.replace(archive)
        finally:
            download.unlink(missing_ok=True)
    with archive.open("rb") as f:
        if hashlib.file_digest(f, "sha256").hexdigest() != SHA:
            raise ValueError("Atmosphere Forge 1.4.0 ZIP checksum mismatch")
    version = subprocess.check_output([godot, "--version"], text=True).strip()
    if not version.startswith("4.7.2.stable"):
        raise ValueError("Weather assets require Godot 4.7.2 stable for import")
    stage = cache / SHA
    with ZipFile(archive) as z:
        for name in z.namelist():
            if name.startswith(("addons/atmosphere_forge/", "voyage/data/")) and not name.endswith("/"):
                z.extract(name, stage)
    (stage / "project.godot").write_text('config_version=5\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    subprocess.run([godot, "--headless", "--editor", "--path", str(stage), "--import"], check=True)
    files = {}
    for folder in ["addons", "voyage"]:
        for file in (stage / folder).rglob("*"):
            if file.is_file() and file.suffix not in {".uid", ".png"}:
                files[file.relative_to(stage).as_posix()] = file
    for file in (stage / ".godot/imported").glob("*.ctex"):
        files[file.relative_to(stage).as_posix()] = file
    # The original game also defines global classes used by its other add-ons.
    original = (root / "runtime/import-cache/global_script_class_cache.cfg").read_text()
    imported = (stage / CLASS_CACHE).read_text()
    existing = [r for r in re.findall(r"\{[^{}]*\}", original) if "res://addons/atmosphere_forge/" not in r]
    combined = re.findall(r"\{[^{}]*\}", imported) + existing
    merged = cache / "merged-classes.cfg"
    merged.write_text("list=[" + ", ".join(combined) + "]\n")
    files[CLASS_CACHE] = merged
    for imp in (stage / "addons").rglob("*.png.import"):
        for path in re.findall(r'^path="res://([^"]+)"', imp.read_text(), re.M):
            if path not in files:
                raise ValueError("Missing imported texture " + path)
    files["addons/atmosphere_forge/Godot-Licenses.txt"] = root / "windows/Licenses/Atmosphere-Forge/Godot-Licenses.txt"
    return files
