# Port Royal Atlantic

The tag `v0.4.28` identifies the Windows x64 playtest baseline. Its 21 installation files can be checked against `release/windows-0.4.28.sha256`.

## Build and play on Windows

Install Git and Python 3.11 or newer. The first build unpacks the original runtime assets from release/asset-pack and restores the original v0.4.28 and v0.4.29 tags locally. Allow about 4 GB for a first build. From the repository root run:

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
