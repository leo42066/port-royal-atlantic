#!/bin/bash
set -euo pipefail
mkdir -p .cache/global game/globe
file=.cache/global/relief.zip
if [ ! -s "$file" ]; then
 curl -fLsS --retry 2 'https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO1/data/ice_surface/grid_registered/binary/etopo1_ice_g_i2.zip' -o "$file" || curl -fLsS --retry 2 'https://www.ncei.noaa.gov/data/oceans/ncei/etopo1/data/ice_surface/grid_registered/binary/etopo1_ice_g_i2.zip' -o "$file"
fi
sha256sum "$file"
unzip -l "$file" | head
if [ -n "${GITHUB_REPOSITORY:-}" ];then
 url=$(curl -fsSL "https://api.github.com/repos/$GITHUB_REPOSITORY/releases/tags/v0.5.2" | python -c 'import json,sys;print(next((x["browser_download_url"] for x in json.load(sys.stdin)["assets"] if "waterfront" in x["name"].lower()),""))')
 if [ -n "$url" ];then curl -fLsS "$url" -o .cache/global/waterfront.zip;sha256sum .cache/global/waterfront.zip;fi
fi
if [ ! -s game/globe/graph.json ];then python -u tools/earth.py;fi
if [ -f tools/world_test.sh ];then bash tools/world_test.sh;fi
