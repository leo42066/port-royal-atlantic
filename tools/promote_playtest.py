"""Copy one approved, verified game release between the owner's GitHub repositories."""
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile

TAG = "v0.6.4-playtest.8"
GAME = "Port-Royal-Atlantic-0.6.4-playtest.8"
ARCHIVE = GAME + "-Full-Windows-x64.zip"
FORM = "verified-game-transfer.cms"
HANDOFF_REF = "release/playtest8-delivery"
OLD_FORM = "approved-playtest-transfer.cms"
DRAFT_ID = 472966397
BEGIN_KEY = "<!-- playtest-transfer-certificate"
END_KEY = "end-playtest-transfer-certificate -->"
REPO = "leo42066/port-royal-atlantic"
CHECKSUMS = json.loads((Path(__file__).with_name("playtest8-approved-digests.json")).read_text())
NAMES = {ARCHIVE, "SHA256SUMS.txt", "WORLD-TESTS.txt", "WINDOWS-AUTOSAVE.txt", "RENDERED-WATCH.zip", "FORGE-ACCEPTANCE.txt"}
HOSTS = {"objects.githubusercontent.com", "release-assets.githubusercontent.com"}

def require(ok, message):
    if not ok:
        raise RuntimeError(message)

def gh(*args):
    return subprocess.check_output(["gh", *args], text=True)

def release():
    return json.loads(gh("api", f"repos/{REPO}/releases/{DRAFT_ID}"))

def save_notes(body):
    subprocess.run(["gh", "api", "--method", "PATCH", f"repos/{REPO}/releases/{DRAFT_ID}", "--input", "-", "--silent"],
                   text=True, input=json.dumps({"body": body, "tag_name": TAG, "target_commitish": "release/0.6.4-playtest.8", "draft": True}), check=True)

def restore_notes():
    info = release()
    body = info["body"] or ""
    if BEGIN_KEY in body and END_KEY in body:
        prefix, _, rest = body.partition(BEGIN_KEY)
        _, _, suffix = rest.partition(END_KEY)
        save_notes(prefix.rstrip() + suffix)

def delete_asset(asset):
    gh("api", "--method", "DELETE", f"repos/{REPO}/releases/assets/{asset['id']}")

def receive_form():
    # Only this ephemeral release runner can decrypt the current handoff.
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:3072", "-noenc", "-days", "1",
                    "-subj", "/CN=Port Royal Playtest 8 delivery", "-keyout", "release.key", "-out", "release.crt"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    restore_notes()
    body = release()["body"] or ""
    save_notes(body.rstrip() + "\n\n" + BEGIN_KEY + "\n" + Path("release.crt").read_text() + END_KEY)
    try:
        print("Waiting for the six approved release files.", flush=True)
        deadline = time.monotonic() + 1200
        while time.monotonic() < deadline:
            packet = subprocess.run(["gh","api",f"repos/{REPO}/contents/verified-game-transfer.b64?ref={HANDOFF_REF}",
                                     "--jq",".content"],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL)
            if packet.returncode == 0:
                Path(FORM).write_bytes(base64.b64decode(base64.b64decode(packet.stdout)))
                break
            time.sleep(6)
        else:
            raise RuntimeError("Encrypted game transfer did not arrive")
        subprocess.run(["openssl", "cms", "-decrypt", "-binary", "-inform", "DER", "-in", FORM,
                        "-recip", "release.crt", "-inkey", "release.key", "-out", "transfer.json"],
                       check=True, stderr=subprocess.DEVNULL)
        return json.loads(Path("transfer.json").read_text())
    finally:
        restore_notes()

def digest(file):
    with file.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

def fetch(item):
    name = item["name"]
    url = urllib.parse.urlsplit(item["download"])
    require(url.scheme == "https" and url.hostname in HOSTS and not url.username and not url.password
            and url.port in (443, None) and url.path.startswith("/github-production-release-asset/"),
            "Unexpected download service for " + name)
    expected = CHECKSUMS[name]
    require(item["digest"] == expected["digest"] and item["size"] == expected["size"], "Input mismatch for " + name)
    if name != ARCHIVE:
        receipts = json.loads(Path(__file__).with_name("playtest8-receipts.json").read_text())
        Path(name).write_bytes(base64.b64decode(receipts[name], validate=True))
        require(Path(name).stat().st_size == expected["size"] and "sha256:" + digest(Path(name)) == expected["digest"],
                "Receipt checksum mismatch for " + name)
        return
    # Omit signed query strings from terminal output, including on HTTP exceptions.
    try:
        with urllib.request.build_opener(NoRedirect).open(item["download"], timeout=180) as response, open(name, "wb") as out:
            written = 0
            for chunk in iter(lambda: response.read(4 << 20), b""):
                written += len(chunk)
                require(written <= expected["size"], "Oversized file " + name)
                out.write(chunk)
    except urllib.error.HTTPError as exc:
        raise RuntimeError(f"{name} download returned HTTP {exc.code}") from None
    except urllib.error.URLError:
        raise RuntimeError(f"Unable to download {name}") from None
    require(Path(name).stat().st_size == expected["size"] and "sha256:" + digest(Path(name)) == expected["digest"], "File mismatch for " + name)
    print("Verified", name, expected["digest"], flush=True)

def validate_package():
    archive_sum = digest(Path(ARCHIVE))
    require(Path("SHA256SUMS.txt").read_text().split() == [archive_sum, ARCHIVE], "ZIP checksum receipt mismatch")
    world = Path("WORLD-TESTS.txt").read_text()
    require("LANDMARKS transits=56" in world and "failures=0" in world, "Missing bridge clearance results")
    with zipfile.ZipFile(ARCHIVE) as game:
        require(game.testzip() is None, "ZIP CRC check failed")
        for name in ["PortRoyalAtlantic.pck", "PortRoyalAtlantic.exe"]:
            with game.open(f"{GAME}/{name}") as stream:
                sha = hashlib.file_digest(stream, "sha256").hexdigest()
            require(sha + "  " + name in world, "Game component mismatch for " + name)
            if name.endswith(".pck"):
                pack_sum = sha
        for filename in ["Deck-Stars-4K.png", "Deck-Moon-4K.png", "Dusk-Thunder.mp4"]:
            require(game.getinfo(f"{GAME}/Review/Playtest8/{filename}").file_size > 100000, "Missing " + filename)
    acceptance = Path("FORGE-ACCEPTANCE.txt").read_text()
    require(pack_sum in acceptance and archive_sum in acceptance and "HOST PASS" in acceptance, "Wrong weather acceptance pack")
    require(re.search(r"^REALTIME.*manual and reload=true", Path("WINDOWS-AUTOSAVE.txt").read_text(encoding="utf-8-sig"), re.M), "Missing native autosave result")
    with zipfile.ZipFile("RENDERED-WATCH.zip") as watch:
        require(watch.read("game-pack.sha256").decode().split()[0] == pack_sum, "Rendered watch used another pack")
        require(re.search(rb"^WATCH .*failures=0", watch.read("extended-watch.log"), re.M), "Rendered sailing QA failed")

def main():
    require(os.environ["GITHUB_REPOSITORY"] == REPO and set(CHECKSUMS) == NAMES, "Unexpected release")
    with tempfile.TemporaryDirectory() as tmp:
        os.chdir(tmp)
        target = release()
        require(target["draft"] and target["tag_name"] in {TAG, "untagged-1e2a2661c39950e6319b"} and target["target_commitish"] in {"release/0.6.4-playtest.8", os.environ["PRA_SOURCE"]},
                "Release is not the expected draft")
        files = receive_form()
        require(len(files) == len(NAMES) and {f["name"] for f in files} == NAMES, "Unexpected files in transfer")
        for item in files:
            fetch(item)
        validate_package()
        current = {a["name"]: a["digest"] for a in target["assets"]}
        require(set(current) <= NAMES | {FORM, OLD_FORM}, "Unexpected pre-existing release asset")
        for name in sorted(NAMES):
            if name in current:
                require(current[name] == CHECKSUMS[name]["digest"], "Existing asset differs: " + name)
            else:
                sent = subprocess.run(["curl", "--silent", "--show-error", "--fail", "--output", os.devnull,
                                "-H", "Authorization: Bearer " + os.environ["GH_TOKEN"],
                                "-H", "Content-Type: application/octet-stream", "--data-binary", "@" + name,
                                f"https://uploads.github.com/repos/{REPO}/releases/{DRAFT_ID}/assets?name={name}"])
                require(sent.returncode == 0, "Upload failed for " + name)
        latest = {a["name"]: a["digest"] for a in release()["assets"]}
        require(all(latest.get(n) == CHECKSUMS[n]["digest"] for n in NAMES), "GitHub upload digest mismatch")
        for asset in release()["assets"]:
            if asset["name"] in {FORM, OLD_FORM}:
                delete_asset(asset)
        require({a["name"] for a in release()["assets"]} == NAMES, "Draft still has a temporary transfer asset")
        print("Ready for publication. The release draft contains the verified game and its five receipts.")

if __name__ == "__main__":
    main()
