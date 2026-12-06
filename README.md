# Port Royal Atlantic

The worldwide playtest is on `voyage/world-ports`. [World guide and source setup](WORLD.md) · [Windows release](https://github.com/leo42066/port-royal-atlantic/releases/tag/v0.6.4-playtest.4)

## Earlier releases

The 0.5.2 harbor life playtest is on branch `voyage/harbor-life` and tag `v0.5.2`. [Download the full Windows game](https://github.com/leo42066/port-royal-atlantic/releases/tag/v0.5.2) or [read the verification report](windows/Review/Harbor-Life-0.5.2.md). Clone this version with `git clone --branch voyage/harbor-life https://github.com/leo42066/port-royal-atlantic.git`. Run `python tools/build.py` with Godot 4.7.2. This release retains the 0.5.1 weather dependency and map.

The 0.5.1 world weather playtest is on branch `voyage/forge-world` and tag `v0.5.1`. [Download the full Windows game](https://github.com/leo42066/port-royal-atlantic/releases/tag/v0.5.1) or read the [weather review](windows/Review/World-Weather-0.5.1.md). The [Americas guide](windows/Review/Americas-0.5.0.md) covers the canal and 49 ports. Select Continue to resume a voyage. The first migration of a 0.5.0 career preserves a backup. For the source use `git clone --branch voyage/forge-world https://github.com/leo42066/port-royal-atlantic.git` and run `python tools/build.py` with Godot 4.7.2 stable. The earlier records below describe previous releases.


Version `0.4.42` adds live chart routing, the rope hook and timed charcoal, with changes to traffic, coastlines, whales and ship fittings. [Read the playtest record](windows/Review/Voyage-0.4.42.md).

Version `0.4.41` restores the v0.4.28 fishing fight and adds visible, audible water barrel spills, a two-pane chest and new charcoal art. [Read the tests and limitations](windows/Review/Stores-0.4.41.md). Keep the original fishing behavior in future changes.

**Picking this project up in a new chat?** Read the [development handoff and recovery guide](HANDOFF.md) for the working branch, the tested game tag, and instructions for rebuilding offline.

Version `0.4.40` addresses the December voyage report, including hold jitter, storm transitions, sea patterns, traffic hulls and masonry under porches. [Read the measurements and open issues](windows/Review/Critical-0.4.40.md). The full Windows build includes Measure-Trip.cmd for checking frame times on the RX 580.

Version `0.4.39` widens the trading ketch, restores the original fishing controls, and adds free storage chests, spillable drinking-water barrels, charcoal and a quantity-based provisions counter. The [Voyage #2 review](windows/Review/Voyage-2-0.4.39.md) lists controls, measured results and remaining playtest questions.

Version `0.4.38` raises the trading ketch’s mizzen and the foot of its forward course for a clearer view from the tiller. Existing careers pick up the rig change on Continue.

Version `0.4.37` lights both sides of each working berth and the walk along its pier. Shore and player-ship lanterns use the approved 4× light output. The open cargo steps on the ketch and sloop now connect the deck to the hold.

Version `0.4.36` adds mountable candle lanterns at Provisions along with distant stern lights on merchant traffic and a phase-aware lunar reflection on the sea. Walk aboard with empty hands, choose a lantern in Inventory and aim at ship timber. Left click hangs it, right click cancels, and F takes it down again.

Version `0.4.35` integrates Atmosphere Forge 1.3.0 into the game’s voyage clock, sail forces, sky, sea and wet surfaces. F12 saves a weather record alongside each in-voyage screenshot.

Version `0.4.34` corrects the rear window texture inside provisions shops. Version `0.4.33` restores lateral movement across the gangplank, clears the planted edges of the port streets and replaces the display pottery in every provisions shop. Version `0.4.32` adds hand-plotted routes and remaining distance, wind-driven sea states, draft-aware NPC shipping, grouped fish and adjustable fishing-line grip. It corrects waterfront buildings and rain previews. Version `0.4.31` adds a walkable gangplank at working berths and walkable steps under the open cargo hatch. Version `0.4.30` makes the sea and bow wash easier to hear underway and brings up the water alongside the quay. The Audio settings preview follows the same levels. The tag `v0.4.29` identifies the Passage Fort sailing and ship timber playtest. The tag `v0.4.28` identifies the Windows x64 playtest baseline. Its 21 installation files can be checked against `release/windows-0.4.28.sha256`.

## Build and play on Windows

Install Python 3.11 or newer and Godot 4.7.2 stable. Put the Godot editor on PATH as `godot`, or pass `--godot PATH`. The build restores the pinned weather ZIP from the v0.4.35 release. For an offline build, pass `--forge-from PATH` and use the populated soundtrack cache. From the repository root run:

```powershell
py -3 tools/build.py
.\build\windows\PortRoyalAtlantic.exe
```

The first build downloads the original Scott Buckley recordings and verifies each checksum. Subsequent builds use the local cache. To build offline using the recordings from an existing 0.4.28 install, run `py -3 tools/build.py --music-from "C:\Games\Port Royal Atlantic\PortRoyalAtlantic.pck"`. Allow about 1.5 GB beyond the checkout for the soundtrack cache and the first Windows build.

## Making a gameplay fix

Edit the GDScript, scenes, shaders and gameplay data in `game/`, then rerun the build command. The pack builder replaces the compiled resource mapping for an edited script or scene. Unchanged resources retain the shipped bytes. The Windows executable picks up its adjacent game pack. On Linux, run the rebuilt pack with the matching Godot 4.7.2 editor binary using `godot --main-pack build/windows/PortRoyalAtlantic.pck`. Use a separate OS profile or a backup of your save when testing destructive gameplay cases.

## What the repository contains

- `game/` holds 114 editable scripts. The 36 scripts shipped as text retain their original bytes. Of the 78 shipped as token buffers, 68 matched archived source directly and 10 were recovered from the shipped tokens. All 78 retokenized identically with Godot 4.7.2. The 37 editable scenes and resource files were serialized from the release.
- `runtime/` contains imported models, textures, audio, resource mappings and the compressed Windows engine template. `release/layout.json` records the file layout and recording hashes. These inputs allow a fresh clone to build without an earlier version of the game.
- `windows/` contains installation notices, soundtrack credits and review files. `qa/` contains in-engine checks. Large original Blender and plant-authoring projects are held separately. Build the pack before running the game; the game directory on its own is a source tree with imported dependencies stored under runtime.

## Passage Fort sailing check for 0.4.29

The coastal sloop now uses true wind for its speed curve and apparent wind for sheet trim and heel. It carries more momentum while the sail luffs. The helm test uses the outbound channel's first reach and bend, samples the middle and each bank, then sails through turns with the normal rudder input. Two repeatable weather conditions are included.

| Headless Godot 4.7.2 measurement | 0.4.28 | 0.4.29 |
| --- | --- | --- |
| Boat speed after bearing away roughly 18° in the middle of the first reach in the lighter easterly case | 3.13 kn | 5.88 kn |
| Lowest speed across 16 tacks (72° or 84° total turn, 4.28 kn entering) | 1.83 kn | 3.41 kn |

To repeat, rebuild the pack from each tag, then run both packs with the **0.4.29** copy of `qa/outbound_tacks.gd` using the Godot editor's `--headless --main-pack <pack> --script <absolute-script-path>` options and a disposable user profile. The Windows export reads its adjacent pack directly.

Four recorded timber creaks replace the synthesized hull and rig cues. The in-engine audio check is `qa/ship_timber.gd`. Recording sources and edits are listed in `windows/Licenses/Ship-timber.txt`. The automated checks cover playback routing. Final mix and helm feel are for the Windows playtest.
