#!/bin/bash
set -euo pipefail
tag=v0.6.4-playtest.5
zip=Port-Royal-Atlantic-0.6.4-playtest.5-Full-Windows-x64.zip
dir=Port-Royal-Atlantic-0.6.4-playtest.5
src=build/windows
test -s "$src/PortRoyalAtlantic.exe";test -s "$src/PortRoyalAtlantic.pck";test -s "$src/MUSIC_CREDITS.txt"
mkdir -p "$src/Review/Augustine"
cp qa/review/augustine/*.jpg "$src/Review/Augustine/"
cp PLAYTEST-5.md "$src/"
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
grep -q 'ROOMS 740 variants 48 failed 0' /tmp/world_rooms
{
 echo "Port Royal Atlantic 0.6.4-playtest.5 worldwide candidate $GITHUB_SHA"
 grep -H "^AUGUSTINE" /tmp/augustine-old /tmp/augustine-new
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
Extract the full Windows x64 ZIP, run PortRoyalAtlantic.exe, and choose Continue. Playtest 5 preserves Playtest 4 career data and the localized merchant traffic system.

This update includes the live chart cache and recenter button, port visit markers, earlier harbor loading, St. Augustine office and sign corrections, shipyard previews and confirmation, keyboard and HUD options, masthead flags and wildlife changes.

[Changes, measurements and remaining work](https://github.com/$GITHUB_REPOSITORY/blob/$tag/PLAYTEST-5.md) · [Office comparisons](https://github.com/$GITHUB_REPOSITORY/tree/$tag/qa/review/augustine) · [Verification run](https://github.com/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID)

The RX 580 frame rate and real voyage still need a player test. The geography audit identified missing inland water. New waterways, locks and landmarks are still in development.
EOF
export GH_REPO="$GITHUB_REPOSITORY"
gh release create "$tag" "$zip" SHA256SUMS.txt WORLD-TESTS.txt --target "$GITHUB_SHA" --draft --prerelease --title 'Port Royal Atlantic 0.6.4-playtest.5 · Chart and harbor corrections' --notes-file release.md
