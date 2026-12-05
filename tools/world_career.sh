set -eu
export XDG_DATA_HOME=$(mktemp -d)
trap 'rm -rf "$XDG_DATA_HOME"' EXIT
if [ ! -s /tmp/music.pck ];then
 curl -fLsS --retry 5 --retry-all-errors --connect-timeout 15 'https://github.com/leo42066/port-royal-atlantic/releases/download/v0.5.2/Port-Royal-Atlantic-0.5.2-Full-Windows-x64.zip' -o /tmp/prev.zip
 unzip -p /tmp/prev.zip '*/PortRoyalAtlantic.pck' >/tmp/music.pck
 rm /tmp/prev.zip
fi
for test in world_previous world_career;do
 pck=/tmp/music.pck
 if [ "$test" = world_career ];then pck=build/windows/PortRoyalAtlantic.pck;fi
 timeout 120 godot --headless --fixed-fps 60 --main-pack "$pck" --script "$PWD/qa/$test.gd" >"/tmp/$test" 2>&1 || { grep -E '^(CAREER|SCRIPT ERROR|ERROR:)' "/tmp/$test"|head;exit 1; }
 if grep -E '^SCRIPT ERROR' "/tmp/$test";then exit 1;fi
done
grep '^CAREER' /tmp/world_career
rm /tmp/music.pck
