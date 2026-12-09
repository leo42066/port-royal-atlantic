# Fishing 2.0 art handoff

[Download the full ZIP](https://github.com/leo42066/port-royal-atlantic/releases/download/fishing-2.0-assets/Port-Royal-Atlantic-Fishing-2.0-Complete.zip) · [Release page](https://github.com/leo42066/port-royal-atlantic/releases/tag/fishing-2.0-assets) · [SHA-256](SHA256SUMS.txt)

This is the final 915,239,440-byte asset handoff for Port Royal Atlantic. It contains editable Blender masters, Godot GLBs, PBR maps, animations, inventory art, 4K review images and the validation records. The archive includes all 43 catch species, the 27 revised fish, 43 cooked finishes, four rods and reels, the rail mount, 18 baits, six lures and modular tackle.

## Using the package

1. Verify the download against `SHA256SUMS.txt`. In PowerShell run `Get-FileHash .\Port-Royal-Atlantic-Fishing-2.0-Complete.zip -Algorithm SHA256`.
2. Extract the entire ZIP together. Start with `READ-ME-FIRST.md`. Keep `Blender Source` and `Godot Exports` side by side so the shared texture links resolve.
3. Open `Godot Exports/project.godot` separately in Godot 4.7.2 for inspection. For integration, read `Documentation/Godot-Integration.md` and `Documentation/Asset-Manifest.json`. Keep the game's own project settings and saves.
4. For the inventory and shops, look in `UI Icons/Fish`, `UI Icons/Grilled` and `UI Icons/Equipment`. The fish directories include two bait minnows in addition to the 43 catch species. All 143 PNGs are transparent.

The release contains art files and a standalone viewer. Gameplay, shop rules, balancing and line physics stay with the game team. Station tests used static hull geometry. Recheck clearances under sail and profile performance on the RX 580 before integration.

The single release ZIP is the distribution copy. The staging manifest records temporary transfer objects for publication, which may be garbage-collected by GitHub after the handoff.
