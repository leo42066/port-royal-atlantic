#!/bin/bash
set -euo pipefail
tag=v0.6.4-playtest.4
zip=Port-Royal-Atlantic-0.6.4-playtest.4-Full-Windows-x64.zip
dir=Port-Royal-Atlantic-0.6.4-playtest.4
src=build/windows
test -s "$src/PortRoyalAtlantic.exe";test -s "$src/PortRoyalAtlantic.pck";test -s "$src/MUSIC_CREDITS.txt"
cp WORLD.md "$src/WORLD.md"
cp tools/Log-Voyage.cmd "$src/"
cp LOCAL-TRAFFIC.md OFFSHORE-064.md "$src/"
mkdir -p "$src/Review/Sterns"
test "$(find /tmp/stern-review -name '*.jpg' | wc -l)" -eq 14
cp /tmp/stern-review/*.jpg "$src/Review/Sterns/"
mkdir -p "$src/Licenses/Regional-Buildings" "$src/Review/Waterfronts"
test "$(find /tmp/review -name '*.jpg' | wc -l)" -eq 24
cp /tmp/review/*.jpg "$src/Review/Waterfronts/"
cp release/districts/ART-MANIFEST.json "$src/Review/Waterfronts/"
grep -q 'DISTRICTS 12 failed 0' /tmp/district_cargo
cp -R .cache/global/kit/Licenses/. "$src/Licenses/Regional-Buildings/"
cp game/globe/LICENSE.flag "$src/Licenses/Flag-icons.txt"
python - <<'PY'
import json,csv
a=json.load(open('game/data/atlas.json'))['ports']+json.load(open('game/americas/ports.json'))+json.load(open('game/globe/calls.json'))
with open('build/windows/PORTS.csv','w',encoding='utf-8-sig',newline='') as f:
 w=csv.writer(f);w.writerow(['Port ID','Port','Latitude','Longitude'])
 for i,p in enumerate(a):w.writerow([i,p['name'],p.get('lat'),p.get('lon')])
PY
grep -q 'ROOMS 740 variants 48 failed 0' /tmp/world_rooms
{
 echo "Port Royal Atlantic 0.6.4-playtest.4 offshore candidate $GITHUB_SHA"
 grep "^LOCAL" /tmp/local_traffic
 grep "^STERNS" /tmp/clean_sterns
 grep -E "^(CORRECTIVE|POLAR|CAMERA|CHART)" /tmp/corrective
 echo "Verified original art resources are listed in Review/Waterfronts/ART-MANIFEST.json."
 (cd "$src" && sha256sum PortRoyalAtlantic.pck PortRoyalAtlantic.exe)
 echo "https://github.com/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
 echo
 grep -hE '^(SURVEY|TRAFFIC|ICE|LIVE|ROOMS|WEATHER)' /tmp/world_ports /tmp/world_traffic /tmp/world_rooms
 grep '^CAREER' /tmp/world_career
 grep '^DISTRICT' /tmp/district_cargo
 echo 'Linux Godot rendered review views. See the linked workflow for the Windows startup check before publication.'
 echo 'Headless shutdown diagnostics follow.'
 grep -h 'leaked at exit' /tmp/world_rooms | sort -u || :
} > "$src/WORLD-TESTS.txt"
cp "$src/WORLD-TESTS.txt" /tmp/
mv "$src" "/tmp/$dir"
cd /tmp
zip -1 -q -r "$zip" "$dir"
unzip -tq "$zip"
sha256sum "$zip" > SHA256SUMS.txt
cat > release.md <<EOF
Merchant voyages now run around the player. Follow one ship from port to port, watch arrivals while docked, or head off the lanes into quiet water. The cap is four active merchants, with a 100-second grace period beyond 2.1 km. See [tests and timing results](https://github.com/$GITHUB_REPOSITORY/blob/$tag/LOCAL-TRAFFIC.md) for save conversion and measured CPU costs. Extract the full ZIP into a fresh folder and launch PortRoyalAtlantic.exe. Back up your career first. Log-Voyage.cmd records frame times for the pending RX 580 test.


[Player views](https://github.com/$GITHUB_REPOSITORY/tree/review/globe-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT/review-world) · [Test run](https://github.com/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID) · [Build and playtest guide](https://github.com/$GITHUB_REPOSITORY/blob/$tag/WORLD.md)

Boston, Port Royal, Salvador, London, Cádiz, Elmina, Zanzibar, Muscat, Kochi, Guangzhou, Nagasaki and Honolulu have individual layouts with working freight, provision shops and shipyards. The ZIP includes 24 player views in Review/Waterfronts. Back up your career before choosing a new starting port.

Extended sailing and RX 580 performance still need player testing. Headless tests log shutdown allocation warnings in WORLD-TESTS.txt. Building families and hull designs are shared regionally.
EOF
export GH_REPO="$GITHUB_REPOSITORY"
gh release create "$tag" "$zip" SHA256SUMS.txt WORLD-TESTS.txt --target "$GITHUB_SHA" --draft --prerelease --title 'Port Royal Atlantic 0.6.4-playtest.4 · Nearby merchant traffic' --notes-file release.md
