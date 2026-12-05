#!/bin/bash
set -euo pipefail
tag=v0.6.3
zip=Port-Royal-Atlantic-0.6.3-Full-Windows-x64.zip
dir=Port-Royal-Atlantic-0.6.3
src=build/windows
test -s "$src/PortRoyalAtlantic.exe";test -s "$src/PortRoyalAtlantic.pck";test -s "$src/MUSIC_CREDITS.txt"
cp WORLD.md "$src/WORLD.md"
mkdir -p "$src/Licenses/Regional-Buildings"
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
 echo "Port Royal Atlantic world playtest $GITHUB_SHA"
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
Twelve ports now use the waterfront studies in the sailing game. The other 173 keep their existing layouts. Extract the full Windows ZIP to a fresh folder and launch PortRoyalAtlantic.exe. It includes the game pack, music, credits, port list and world guide. The world career uses its own save.

[Player views](https://github.com/$GITHUB_REPOSITORY/tree/review/globe-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT/review-world) · [Test run](https://github.com/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID) · [Build and playtest guide](https://github.com/$GITHUB_REPOSITORY/blob/$tag/WORLD.md)

This prerelease needs extended sailing and RX 580 testing. Building families and hull designs are shared regionally.
EOF
export GH_REPO="$GITHUB_REPOSITORY"
gh release create "$tag" "$zip" SHA256SUMS.txt WORLD-TESTS.txt --target "$GITHUB_SHA" --draft --prerelease --title 'Port Royal Atlantic 0.6.3 · Waterfront districts' --notes-file release.md
