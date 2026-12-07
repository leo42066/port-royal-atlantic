#!/bin/bash
set -euo pipefail
python tools/verify_seaways.py > /tmp/seaways
cat /tmp/seaways
python - <<'PY'
import numpy as np,zlib
from scipy.ndimage import maximum_filter
from pathlib import Path
p=Path('game/globe')
a=np.frombuffer(zlib.decompress((p/'relief.bin').read_bytes()),'<f2').reshape(5251,7501).astype('f4')
b=maximum_filter(a,17)[::4,0:7500:4].astype('<f2')
(p/'peaks.bin').write_bytes(zlib.compress(b.tobytes()))
PY
if [ -f tools/world_kit.py ]; then python tools/world_kit.py; fi
if [ ! -d .cache/music ];then
 curl -fLsS --retry 3 'https://github.com/leo42066/port-royal-atlantic/releases/download/v0.5.2/Port-Royal-Atlantic-0.5.2-Full-Windows-x64.zip' -o /tmp/prev.zip
 unzip -p /tmp/prev.zip '*/PortRoyalAtlantic.pck' > /tmp/music.pck;rm /tmp/prev.zip
fi
if [ -s /tmp/music.pck ];then python tools/world_music.py;fi
python tools/world_flags.py
python tools/world_cover.py
python tools/build.py >/tmp/buildlog 2>&1 || { tail -25 /tmp/buildlog; exit 1; }
grep -ril 'class_name ForgeVoyageMap' .cache --include='*.gd' |head -1|xargs -r grep -A25 "func chart_metres" || true
parallel_reviews=false
if [ "${GITHUB_ACTIONS:-}" = true ];then
 if [ "$GITHUB_REPOSITORY" = leo42066/port-royal-build-inputs ]; then
  # Private runners have a smaller memory allowance. Keep the same reviews
  # while avoiding several simultaneous Godot instances loading the globe.
  bash tools/world_career.sh > /tmp/career_run 2>&1 || { tail -30 /tmp/career_run; exit 1; }
  XDG_DATA_HOME=$(mktemp -d) bash tools/world_review.sh > /tmp/review_run 2>&1 || { tail -30 /tmp/review_run; exit 1; }
 else
  parallel_reviews=true
  bash tools/world_career.sh > /tmp/career_run 2>&1 & career=$!
  XDG_DATA_HOME=$(mktemp -d) bash tools/world_review.sh > /tmp/review_run 2>&1 & review=$!
 fi
fi
fail=0
for test in voyage_slots passage_442 clean_sterns corrective world_ports world_traffic local_traffic district_cargo world_rooms world_departures career_systems hull_trials passage_parity port_fittings port_lifecycle chart_waypoints loose_gear inland_lockages landmark_clearance fish_market_awards helm_weather_cases sea_strike_audio;do
 if [ -f qa/$test.gd ];then
  timeout 650 godot --headless --fixed-fps 60 --main-pack build/windows/PortRoyalAtlantic.pck --script "$PWD/qa/$test.gd" >"/tmp/$test" 2>&1 & pid=$!
  while kill -0 "$pid" 2>/dev/null;do
    if grep -E 'SCRIPT ERROR|Parse Error' "/tmp/$test";then head -60 "/tmp/$test"; kill "$pid";exit 1;fi
    sleep 2
  done
  grep -E '^(ERROR|SCRIPT ERROR|WALKFAIL|SURVEY|LIVE|SAVE|ROOMS|TRAFFIC|WEATHER|ICE|DISTRICT)' "/tmp/$test" |sort -u |head -50 || true
  wait "$pid" || fail=1
  if grep -E 'SCRIPT ERROR|Parse Error|^ERROR:' "/tmp/$test" |grep -v 'leaked at exit' ;then exit 1;fi
 fi
done

if [ "$parallel_reviews" = true ];then
 wait "$career" || fail=1
 cat /tmp/career_run
 wait "$review" || fail=1
 tail -6 /tmp/review_run
fi
exit $fail
