#!/usr/bin/env bash
# Called from the private release runner. Use the exact downloaded pack.
set -euo pipefail
sudo apt-get update -qq
sudo apt-get install -y -qq xvfb xauth ffmpeg libgl1-mesa-dri > /dev/null
curl -fLsS --retry 3 https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip -o editor.zip
unzip -q editor.zip -d editor
mv editor/Godot* editor/godot
chmod +x editor/godot
mkdir frames
export FLEET_FRAMES="$PWD/frames" LIBGL_ALWAYS_SOFTWARE=1 XDG_DATA_HOME="$PWD/capture-profile" MALLOC_ARENA_MAX=2
pck=$(find "$PWD/capture" -name PortRoyalAtlantic.pck -print -quit)
sha256sum "$pck"
export PRA_GEAR_PACK="$(dirname "$pck")/MarineGear.zip"
xvfb-run -a -s "-screen 0 1280x720x24" editor/godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --main-pack "$pck" --script "$PWD/qa/fleet_walkthrough.gd" 2>&1 | tee film.log
grep -q 'FILM FINISHED .* failures=0' film.log
if grep -E '^SCRIPT ERROR:|^ERROR:' film.log; then exit 1; fi
ffmpeg -v error -framerate 12 -i frames/%04d.jpg -an -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart Fleet-Walkthrough.mp4
ffprobe -v error -show_entries stream=codec_name,width,height,nb_frames,duration Fleet-Walkthrough.mp4
sha256sum Fleet-Walkthrough.mp4

python3 -m zipfile -c Gen2-Deck-Checks.zip frames/inspection
