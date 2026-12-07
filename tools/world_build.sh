#!/bin/bash
set -euo pipefail
mkdir -p .cache/global game/globe
file=.cache/global/relief.zip
if [ ! -s "$file" ]; then
 curl -fLsS --retry 2 'https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO1/data/ice_surface/grid_registered/binary/etopo1_ice_g_i2.zip' -o "$file" || curl -fLsS --retry 2 'https://www.ncei.noaa.gov/data/oceans/ncei/etopo1/data/ice_surface/grid_registered/binary/etopo1_ice_g_i2.zip' -o "$file"
fi
sha256sum "$file"
unzip -l "$file" | head
if [ ! -f .cache/global/waterfront.zip ];then
 curl -fLsS --retry 3 https://github.com/leo42066/port-royal-atlantic/releases/download/waterfront-source/Astra-Waterfront-Buildings.zip -o .cache/global/waterfront.zip
fi
if [ ! -s game/globe/graph.json ];then python -u tools/earth.py;fi
python tools/verify_waterways.py
if [ -f tools/world_test.sh ];then bash tools/world_test.sh;fi
