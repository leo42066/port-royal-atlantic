"""Reassemble and validate the fleet art release from its staged Git objects."""
import base64
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import time
import urllib.error
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parent
REPOSITORY = "leo42066/port-royal-atlantic"
ZIP = "PRA-Fleet-Developer.zip"
EXPECTED = "23d2c2dc28399641510e0d649eadd74f2c8e66423a36d9b97a5d45d7c2f878db"
LENGTH = 367489965


def get_blob(sha):
    request = urllib.request.Request(
        f"https://api.github.com/repos/{REPOSITORY}/git/blobs/{sha}",
        headers={
            "Authorization": "Bearer " + os.environ["GH_TOKEN"],
            "Accept": "application/vnd.github.raw+json",
            "User-Agent": "port-royal-fleet-publisher",
        },
    )
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=120) as response:
                data = response.read()
                if "json" in response.headers.get_content_type() and data.startswith(b"{"):
                    payload = json.loads(data)
                    if payload.get("encoding") == "base64":
                        data = base64.b64decode(payload["content"])
                return data
        except (TimeoutError, urllib.error.URLError) as error:
            if attempt == 3:
                raise
            delay = 3 * 2**attempt
            if isinstance(error, urllib.error.HTTPError):
                delay = max(delay, int(error.headers.get("Retry-After", "0")))
            time.sleep(delay)


def download(row):
    offset, size, sha, digest = row.split()
    data = get_blob(sha)
    if len(data) != int(size) or hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"Invalid transfer object {sha} at byte {offset}")
    return int(offset), data


def build(dest):
    rows = (ROOT / "segments.txt").read_text(encoding="ascii").splitlines()
    whole = hashlib.sha256()
    with dest.open("xb") as out, concurrent.futures.ThreadPoolExecutor(4) as pool:
        for number, (offset, data) in enumerate(pool.map(download, rows), 1):
            if out.tell() != offset:
                raise ValueError(f"Bad offset at segment {number}")
            whole.update(data)
            out.write(data)
            if number % 20 == 0 or number == len(rows):
                print(f"Transferred {number}/{len(rows)} segments", flush=True)
    if dest.stat().st_size != LENGTH or whole.hexdigest() != EXPECTED:
        raise ValueError("Container checksum failed")
    with zipfile.ZipFile(dest) as archive:
        entries = archive.read("Checksums.sha256").decode("utf-8").splitlines()
        if len(entries) != 157 or len(archive.namelist()) != 158:
            raise ValueError("Unexpected file count")
        if "Reports/Hold-removals.csv" not in archive.namelist():
            raise ValueError("Expected the cargo shelf revision")
        for entry in entries:
            digest, path = entry.split("  ", 1)
            if hashlib.sha256(archive.read(path)).hexdigest() != digest:
                raise ValueError(f"Invalid content in {path}")
    print(f"Verified {len(entries)} payload files and {whole.hexdigest()}")


if __name__ == "__main__":
    build(Path(ZIP))
