#!/bin/bash
set -euo pipefail
tag=v0.6.4-playtest.8
zip=Port-Royal-Atlantic-0.6.4-playtest.8-Full-Windows-x64.zip
dir=Port-Royal-Atlantic-0.6.4-playtest.8
src=build/windows
test -s "$src/PortRoyalAtlantic.exe";test -s "$src/PortRoyalAtlantic.pck";test -s "$src/MUSIC_CREDITS.txt"
mkdir -p "$src/Review/Augustine"
cp qa/review/augustine/*.jpg "$src/Review/Augustine/"
cp PLAYTEST-7.md PLAYTEST-7.1.md PLAYTEST-8.md "$src/"
mkdir -p "$src/Review/Playtest7"
cp /tmp/review-seven/*.jpg "$src/Review/Playtest7/"
cp qa/realtime_autosave.gd "$src/Review/Playtest7/"
mkdir -p "$src/Review/Chart"
cp qa/review/chart-revision/*.jpg "$src/Review/Chart/"
cp qa/review/playtest7/measurements.csv "$src/Review/Playtest7/"
cp game/career/trial_balance.json "$src/Review/Playtest7/provisional-balance.json"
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
 echo "Port Royal Atlantic 0.6.4-playtest.8 worldwide candidate ${PRA_GAME_REF:-$GITHUB_SHA}"
 grep -H "^AUGUSTINE" /tmp/augustine-old /tmp/augustine-new
 grep "^VOYAGE" /tmp/voyage_slots
 grep "^PASS All destinations from underway" /tmp/passage_442
 grep "^LOCAL" /tmp/local_traffic
 grep "^STERNS" /tmp/clean_sterns
 grep -E "^(CORRECTIVE|POLAR|CAMERA|CHART)" /tmp/corrective
 grep -hE '^(DEPARTURES|CAREER7 failures|HULLTRIALS|PARITY|FITTINGS|LIFECYCLE completed)' /tmp/{world_departures,career_systems,hull_trials,passage_parity,port_fittings,port_lifecycle}
 grep '^LANDMARKS transits=56 .*failures=0' /tmp/landmark_clearance
 grep -hE '^(LOCKAGES|MARKET failures|HELM |SEA STRIKE|CUTOFF)' /tmp/inland_lockages /tmp/fish_market_awards /tmp/helm_weather_cases /tmp/sea_strike_audio
 grep -hE '^(WAYPOINT|GEAR)' /tmp/chart_waypoints /tmp/loose_gear
 grep '^LANTERN failures' /tmp/visual-seven-lantern_visibility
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

Playtest 8 integrates Atmosphere Forge 1.8.0, adds inland lock passages, and corrects regional fish trading, career milestones, chart waypoints and loose equipment ownership. See the implementation audit for test coverage and external dependencies.

[Changes and verification scope](https://github.com/leo42066/port-royal-atlantic/blob/${PRA_GAME_REF:-$GITHUB_SHA}/PLAYTEST-8.md) · [Build and Windows launch checks](https://github.com/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID)

EOF
export GH_REPO="$GITHUB_REPOSITORY"
if [[ "$GITHUB_REPOSITORY" == leo42066/port-royal-build-inputs ]]; then
  gh release view "$tag" >/dev/null
  gh release upload "$tag" "$zip" SHA256SUMS.txt WORLD-TESTS.txt --clobber
else
  gh release create "$tag" "$zip" SHA256SUMS.txt WORLD-TESTS.txt --target "$GITHUB_SHA" --draft --prerelease --title 'Port Royal Atlantic 0.6.4-playtest.8 · Inland locks and Night Watch' --notes-file release.md
fi
