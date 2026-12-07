#!/bin/bash
set -eu
mkdir -p /tmp/review
timeout 750 xvfb-run -a -s '-screen 0 1280x720x24' godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --fixed-fps 60 --main-pack build/windows/PortRoyalAtlantic.pck --script "$PWD/qa/district_review.gd" >/tmp/pictures 2>&1 || { tail -20 /tmp/pictures;exit 1; }
grep -E '^(ERROR|SCRIPT ERROR|SHADER ERROR)' /tmp/pictures | sort -u | head || true
if grep -E '^(SCRIPT ERROR|SHADER ERROR|ERROR:)' /tmp/pictures | grep -v 'leak';then exit 1;fi
test "$(find /tmp/review -name '*.jpg' | wc -l)" -eq 24
mkdir -p /tmp/stern-review
STERN_REVIEW=/tmp/stern-review timeout 180 xvfb-run -a -s '-screen 0 960x540x24' godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --fixed-fps 60 --main-pack build/windows/PortRoyalAtlantic.pck --script "$PWD/qa/stern_review.gd" >/tmp/stern-views 2>&1
if grep -E '^(SCRIPT ERROR|SHADER ERROR|ERROR:)' /tmp/stern-views | grep -v 'leak';then exit 1;fi
test "$(find /tmp/stern-review -name '*.jpg' | wc -l)" -eq 14
export CAPTURE=/tmp/review-seven
mkdir -p "$CAPTURE"
for scene in lantern_visibility equipment_views shore_helm; do
 timeout 600 xvfb-run -a -s '-screen 0 1280x720x24' godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --disable-vsync --main-pack build/windows/PortRoyalAtlantic.pck --script "$PWD/qa/$scene.gd" >"/tmp/visual-seven-$scene" 2>&1 || { tail -30 "/tmp/visual-seven-$scene";exit 1; }
 if grep -E '^(SCRIPT ERROR|SHADER ERROR|ERROR:)' "/tmp/visual-seven-$scene" |grep -v 'leaked at exit';then exit 1;fi
done
test "$(find "$CAPTURE" -name '*.jpg' | wc -l)" -ge 6
# A private build has a read-only checkout of the game. The same images
# go into its complete Windows ZIP during staging.
if [ "$GITHUB_REPOSITORY" = "leo42066/port-royal-build-inputs" ]; then exit 0; fi
git fetch --depth=1 origin main
git worktree add --detach /tmp/picture-branch FETCH_HEAD
cd /tmp/picture-branch
mkdir -p review-world review-sterns
cp /tmp/stern-review/*.jpg review-sterns/
cp /tmp/review/*.jpg review-world/
git config user.name 'Port Royal Build'; git config user.email 'build@users.noreply.github.com'
git add -f review-world/*.jpg review-sterns/*.jpg
git commit -m 'Capture fleet sterns and regional waterfronts in the playable pack'
git push origin HEAD:refs/heads/review/globe-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT
