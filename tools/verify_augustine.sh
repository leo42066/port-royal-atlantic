#!/bin/bash
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_DATA_HOME="$tmp/data"
archive=Port-Royal-Atlantic-0.6.4-playtest.4-Full-Windows-x64.zip
url=https://github.com/leo42066/port-royal-atlantic/releases/download/v0.6.4-playtest.4
curl -fsSL --retry 4 "$url/SHA256SUMS.txt" > "$tmp/SHA256SUMS.txt"
curl -fsSL --retry 4 "$url/$archive" > "$tmp/$archive"
(cd "$tmp" && sha256sum -c SHA256SUMS.txt)
unzip -p "$tmp/$archive" '*/PortRoyalAtlantic.pck' > "$tmp/old.pck"
rm "$tmp/$archive"
for stage in old new; do
 pack="$tmp/old.pck"
 if [[ "$stage" == new ]]; then pack="build/windows/PortRoyalAtlantic.pck"; fi
 file="/tmp/augustine-$stage"
 STAGE=$stage timeout 180 godot --headless --fixed-fps 60 --main-pack "$pack" --script "$PWD/qa/augustine_career.gd" > "$file" 2>&1 || { tail -25 "$file";exit 1; }
 if grep -E '^(SCRIPT ERROR|ERROR:)' "$file" |grep -v 'leaked at exit';then exit 1;fi
 grep '^AUGUSTINE true' "$file"
done
