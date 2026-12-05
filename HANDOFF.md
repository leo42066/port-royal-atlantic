# Port Royal Atlantic · Start here if the development chat ends

The 0.5.2 harbor life playtest is on branch `voyage/harbor-life` and tag `v0.5.2`. [Download the full Windows game](https://github.com/leo42066/port-royal-atlantic/releases/tag/v0.5.2) or [read the verification report](windows/Review/Harbor-Life-0.5.2.md). Clone this version with `git clone --branch voyage/harbor-life https://github.com/leo42066/port-royal-atlantic.git`. Run `python tools/build.py` with Godot 4.7.2. This release retains the 0.5.1 weather dependency and map.

The 0.5.1 world weather playtest is on branch `voyage/forge-world` and tag `v0.5.1`. [Download the full Windows game](https://github.com/leo42066/port-royal-atlantic/releases/tag/v0.5.1) or read the [weather review](windows/Review/World-Weather-0.5.1.md). The [Americas guide](windows/Review/Americas-0.5.0.md) covers the canal and 49 ports. Select Continue to resume a voyage. The first migration of a 0.5.0 career preserves a backup. For the source use `git clone --branch voyage/forge-world https://github.com/leo42066/port-royal-atlantic.git` and run `python tools/build.py` with Godot 4.7.2 stable. The earlier records below describe previous releases.


Version `0.4.41` restores the v0.4.28 fishing fight and adds visible, audible water barrel spills, a two-pane chest and new charcoal art. [Read the tests and limitations](windows/Review/Stores-0.4.41.md). Keep the original fishing behavior in future changes.

The project belongs to Leonard. The earlier offline recovery drill covers [v0.4.40](https://github.com/leo42066/port-royal-atlantic/releases/tag/v0.4.40), commit `e636446825810ce00ff68f0b89061240729deb7b`. Development is on `voyage/playtest-fixes`. At the time of this handoff `main` is older. Check for subsequent tags and read the latest review before choosing a starting point. The handoff and archive utility were added after the game tag. No gameplay changes were made for this handoff.

## Give this to the next developer

> Continue Port Royal Atlantic from https://github.com/leo42066/port-royal-atlantic/tree/voyage/playtest-fixes. Read HANDOFF.md, README.md and the latest report under windows/Review. Tell me which commit you checked out. Build and run the existing game before editing. Compare against v0.4.40 for hold jitter and popping clouds. Preserve working gameplay. Ask me before reversing an approved design. Report what you actually tested and what still needs my hardware.

## What the player cares about

The core loop is sailing, hauling physical freight, fishing and cooking during a crossing. The aim is a relaxed solo shipping sandbox with freedom to take long voyages. Worldwide expansion, regional shipyards and co-op are ideas for later. The immediate priority is playtesting the existing game.

- Crates and mounted lanterns stay still relative to the rolling ship. Physically moving the bottom crate should disturb the stack. The fishing pole stays steady while idle and bends under load. Reproduce aboard the ketch at Jamestown, far from the chart origin.
- Clouds should form and dissipate while the player keeps looking in one direction. Keep the rain probability slider. Forge 1.4.0 incorporates the former local patches. Update the pinned package in `tools/forge_pack.py` and rerun `tools/test_world_weather.py` for weather changes.
- Preserve manual cargo placement, free walking over the gangplank and into the hold, automatic baiting, tension fishing, charcoal cooking, and the approved lantern lighting. Check outbound tacks from Passage Fort at normal helm zoom.
- Stable 60 FPS on the player's RX 580 is still unverified. Run `Measure-Trip.cmd` cold and warm, excluding F12 captures. Compare with the [December report](windows/Review/Critical-0.4.40.md). The report distinguishes measured fixes from open issues.

## Resume from GitHub

Use Git, Python 3.11+ and Godot 4.7.2 stable. These Windows commands assume the editor is available as `godot`. Otherwise pass `--godot` and its path to the build script.

```powershell
git clone --branch voyage/playtest-fixes https://github.com/leo42066/port-royal-atlantic.git
cd port-royal-atlantic
git log -1 --oneline
git switch -c next-voyage
py -3 tools/build.py
.\build\windows\PortRoyalAtlantic.exe
```

To reproduce the exact historical game, create a separate working branch with `git switch -c reproduce-040 v0.4.40`. Run the build again. Editable scripts, shaders, scenes and data live under `game/`. Imported game assets and the Windows template live under `runtime/`. The build joins them, imports the pinned weather package and restores the 28 licensed recordings. Keep the installation notices and `MUSIC_CREDITS.txt` in every full ZIP. See README.md for the build layout. Tests under `qa/` use disposable user profiles.

## Recover without GitHub

The independent 0.4.40 recovery ZIP contains the Git history reachable from the game tag, the pinned weather ZIP, 28 verified songs, checksums and a restore utility. Extract it, then follow START-HERE.txt. With the three tools installed, run `py -3 voyage_backup.py restore`. This builds a fresh editable checkout on a local branch and checks the resulting Windows executable and pack against the release. Read the output if the pack differs on another platform. The archive contains the handoff separately from the game history so the game tag stays unchanged.

If a chat download expires, recreate the recovery ZIP while GitHub is accessible. Use a full clone on `voyage/playtest-fixes` and the extracted [0.4.40 Windows release](https://github.com/leo42066/port-royal-atlantic/releases/tag/v0.4.40). Supply the actual path to its game pack.

```powershell
py -3 tools/voyage_backup.py create --pack "C:\Games\Port Royal Atlantic\PortRoyalAtlantic.pck"
```

Creation reads the songs from that checked pack and downloads the pinned weather file. Pass `--forge` with its local path to avoid that download. Keep the archive on a separate device. Allow roughly 8 GB free to extract and rebuild. Keep this archive for the 0.4.40 baseline. For later releases, update the tag, hashes and dependencies, generate a new archive and test its restoration before retiring any older backup.

## Things to back up separately

With the game closed, copy the entire Windows career folder at `%APPDATA%\Godot\app_userdata\Port Royal Atlantic`. The active save is `atlantic-v3.cfg`. Keep it private. Also keep the original Blender, Arbor, terrain and weather authoring projects, research and full playtest captures in your own backups. The game repo holds the imported assets required to play and edit the game. It does not preserve every upstream authoring project or the full chat conversation. Keep installers for the three build tools if you need to recover on a disconnected computer.

## Recovery drill completed December 5, 2026

A fresh public clone supplied all 22 commits reachable from the tag. An independent archive was created, extracted and restored into an empty directory with a fresh Godot cache, Python network requests blocked and Git restricted to local files. Git's full integrity check passed. The rebuilt Windows executable and game pack matched the release byte for byte. The hold and cloud checks both exited successfully using the rebuilt pack under Godot 4.7.2 on Linux. The hold check repeated the previously observed shutdown resource warning. Native Windows execution was outside this drill.

The original recovery ZIP was 1,441,693,627 bytes with SHA-256 `c8b636db4175d5285ef64e70ed2ee2988a29cc035014eda506a7bf1e5b20430d`. Regenerated ZIPs may have different archive metadata or updated handoff text. The restore utility verifies the hashes of the game binaries themselves. This drill verifies the tagged baseline. Commit and push later changes so the next developer can recover them too.
