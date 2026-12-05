#!/bin/bash
set -eu
mkdir -p /tmp/review
timeout 750 xvfb-run -a -s '-screen 0 1280x720x24' godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --fixed-fps 60 --main-pack build/windows/PortRoyalAtlantic.pck --script "$PWD/qa/district_review.gd" >/tmp/pictures 2>&1 || { tail -20 /tmp/pictures;exit 1; }
grep -E '^(ERROR|SCRIPT ERROR|SHADER ERROR)' /tmp/pictures | sort -u | head || true
if grep -E '^(SCRIPT ERROR|SHADER ERROR|ERROR:)' /tmp/pictures | grep -v 'leak';then exit 1;fi
test "$(find /tmp/review -name '*.jpg' | wc -l)" -eq 24
git fetch --depth=1 origin main
git worktree add --detach /tmp/picture-branch FETCH_HEAD
cd /tmp/picture-branch
mkdir -p review-world
cp /tmp/review/*.jpg review-world/
git config user.name 'Port Royal Build'; git config user.email 'build@users.noreply.github.com'
git add -f review-world/*.jpg
git commit -m 'Capture regional waterfronts in the playable pack'
git push origin HEAD:refs/heads/review/globe-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT
