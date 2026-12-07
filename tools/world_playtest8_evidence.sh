#!/bin/bash
set -euo pipefail
pack="$PWD/build/windows/PortRoyalAtlantic.pck"
review="$PWD/build/windows/Review/Playtest8"
export PRA_CAPTURES="$review" XDG_DATA_HOME="$RUNNER_TEMP/forge-capture-profile"
mkdir -p "$review/Checks" "$XDG_DATA_HOME"
export LP_NUM_THREADS=3
for name in world_departures world_rooms port_lifecycle voyage_slots loose_gear hull_trials passage_parity inland_lockages landmark_clearance fish_market_awards sea_strike_audio; do
  cp "/tmp/$name" "$review/Checks/$name.log"
done
for scene in helm_weather_cases night_deck; do
  screen=1280x720
  if [[ "$scene" == night_deck ]]; then screen=3840x2160; fi
  PRA_WIDTH=3840 timeout 540 xvfb-run -a -s "-screen 0 ${screen}x24" godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 768x432 --disable-vsync --main-pack "$pack" --script "$PWD/qa/$scene.gd" > "$review/Checks/$scene.log" 2>&1
  cat "$review/Checks/$scene.log"
done
timeout 650 xvfb-run -a -s '-screen 0 1280x720x24' godot --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 12 --write-movie "$RUNNER_TEMP/dusk.avi" --quit-after 480 --main-pack "$pack" --script "$PWD/qa/dusk_thunder.gd" > "$review/Checks/dusk-thunder.log" 2>&1
cat "$review/Checks/dusk-thunder.log"
if ! command -v ffmpeg >/dev/null; then sudo apt-get update -qq && sudo apt-get install -y ffmpeg; fi
ffmpeg -v error -nostdin -y -i "$RUNNER_TEMP/dusk.avi" -c:v libx264 -preset fast -crf 18 -c:a aac -b:a 192k -movflags +faststart "$review/Dusk-Thunder.mp4"
ffprobe -v error -show_entries stream=codec_name,channels,width,height -of compact "$review/Dusk-Thunder.mp4" > "$review/Checks/movie-streams.txt"
grep -q 'codec_name=aac' "$review/Checks/movie-streams.txt"
grep -q 'take=near-' "$review/Checks/dusk-thunder.log"
grep -q 'take=rolling-' "$review/Checks/dusk-thunder.log"
grep -q 'take=far-' "$review/Checks/dusk-thunder.log"
python - "$review" <<'PY'
from pathlib import Path
from PIL import Image
import sys
for name in ('Moon', 'Stars'):
    with Image.open(Path(sys.argv[1]) / f'Deck-{name}-4K.png') as image:
        assert image.size == (3840,2160)
PY
