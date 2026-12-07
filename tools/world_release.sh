#!/bin/bash
set -euo pipefail
tag=v0.6.4-playtest.6.1
zip=Port-Royal-Atlantic-0.6.4-playtest.6.1-Full-Windows-x64.zip
dir=Port-Royal-Atlantic-0.6.4-playtest.6.1
src=build/windows
test -s "$src/PortRoyalAtlantic.exe";test -s "$src/PortRoyalAtlantic.pck";test -s "$src/MUSIC_CREDITS.txt"
mkdir -p "$src/Review/Augustine"
cp qa/review/augustine/*.jpg "$src/Review/Augustine/"
cp PLAYTEST-6.md "$src/"
ECONOMY_REVIEW="$PWD/$src/Review/Economy" godot --headless --main-pack "$src/PortRoyalAtlantic.pck" --script "$PWD/qa/economy_snapshot.gd"
mkdir -p "$src/Review/Inland"
cp qa/review/inland/*.jpg "$src/Review/Inland/"
bash tools/verify_augustine.sh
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
 for i,p in enumerate(a):w.writerow([i,{'Charles Town':'Charleston','Saigon':'Ho Chi Minh City'}.get(p['name'],p['name']),p.get('lat'),p.get('lon')])
PY
grep -q 'ROOMS 776 variants 48 failed 0' /tmp/world_rooms
{
 echo "Port Royal Atlantic 0.6.4-playtest.6.1 worldwide candidate $GITHUB_SHA"
 grep -H "^AUGUSTINE" /tmp/augustine-old /tmp/augustine-new
 grep "^VOYAGE" /tmp/voyage_slots
 grep "^PASS All destinations from underway" /tmp/passage_442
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
Extract the full Windows x64 ZIP, run PortRoyalAtlantic.exe and choose Continue to resume your voyage. The Load Game menu also lets you select a career, manual save or recent autosave.

Playtest 6 revises inland waters, freight identification, save slots, waterfront signage and ship lanterns. The 300-silver escort offer has been removed. Existing balances carry forward.

[Changes and verification scope](https://github.com/$GITHUB_REPOSITORY/blob/$tag/PLAYTEST-6.md) · [Build and Windows launch checks](https://github.com/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID)

EOF
export GH_REPO="$GITHUB_REPOSITORY"
gh release create "$tag" "$zip" SHA256SUMS.txt WORLD-TESTS.txt --target "$GITHUB_SHA" --draft --prerelease --title 'Port Royal Atlantic 0.6.4-playtest.6.1 · Inland waterways and voyage saves' --notes-file release.md
