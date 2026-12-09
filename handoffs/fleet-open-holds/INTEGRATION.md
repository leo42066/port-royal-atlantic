# Port Royal Atlantic • Fleet integration and cargo hold movement

Integrate the revised seven-ship fleet into the latest working Port Royal Atlantic build in Godot 4.7.2. Make the usable floor of every enclosed hold walkable. Deliver a runnable Windows playtest and report the results from that exact build.

[Download PRA-Fleet-Developer.zip](https://github.com/leo42066/port-royal-atlantic/releases/download/fleet-open-holds-v1/PRA-Fleet-Developer.zip) · [Release page](https://github.com/leo42066/port-royal-atlantic/releases/tag/fleet-open-holds-v1)

**SHA-256** `23d2c2dc28399641510e0d649eadd74f2c8e66423a36d9b97a5d45d7c2f878db`  
**Size** 367,489,965 bytes

## Start from the current game

Use the newest active game branch, including any work after 0.6.4 Playtest 10. The asset reference is `dev/0.6.4-playtest.10` at `12eb63b26dd7a4a152611210d15a7d29ee03f207`. Check for newer work before editing. Create a separate integration branch from the current game. The handoff branch exists only to distribute the assets. Preserve ongoing gameplay, environment, Atmosphere Forge and Fishing 2.0 work.

Verify the ZIP hash, extract it together outside the game project, run `python verify.py` and read `README.md` and `Reports/Reference.csv`. See page 26 of the included PDF for the four visible rack removals. This assignment authorizes the movement changes below in addition to the art handoff.

## Integrate the fleet

- Update the Jamaican coastal sloop, New England shallop, two-masted trading ketch, Atlantic merchantman, Dutch fluyt, Spanish fleet galleon and English naval escort. If the previous fleet package is already installed, compare hashes first. The shelf revision changes five hold GLBs per detail level. If the previous package is absent, integrate the entire fleet.
- Map the GLBs to the existing ship paths in the README, retain shared texture paths and keep each LOD distinct. Preserve the authored node names, UV2 for sail deformation, ketch surface order and beam adjustment, shared sail cuts, ship finishes, lanterns and rig pivots. Retain the empty ketch `FreightRacks` compatibility node or make its cleanup null-safe.
- Check the actual Windows packaging path in `tools/build.py`. A stale `.import` or cached scene can hide the new meshes. Reimport changed scenes, textures and dependencies. Verify the finished PCK loads the revised models at every tier. Keep Blender masters, inspection scenes and reference collision GLBs out of the live game. Keep the original collision, grounding and waterline behavior.
- Preserve cargo capacity, saved package transforms, loading physics, original dimensions, handling, controls, sail trim, lights, continuous fishing mounts and all functional attachment points. Keep the sloop’s tool shelf and locker, the working ladders and the structural framing. Leave cargo shelves out. Keep the shallop open with deck freight only.

## Remove the artificial aisle limits

1. Trace live movement and save restoration through `game/voyage.gd`. In Playtest 10 the general hold path clamps sideways travel to 16% of width on each side and lengthwise travel to 40% of length on each end. Inspect `game/art/merchant/merchant_hold.gd` and `game/art/atlantic_fleet/ocean_hold.gd` for the ±0.39 m and ±0.40 m aisle limits in `walk_aisle()`. Review `game/art/ketch/ketch_hold.gd` for doorway and berth restrictions. Follow equivalent code if it has moved.
2. Allow the player to walk from bow to stern and from port to starboard across every connected, unobstructed part of the six enclosed holds. Base the boundary on the actual interior shape at player height, including taper and real obstructions. Allow sliding along walls and diagonal movement. Block passage through the hull, bulkheads, structural timbers, real furniture, closed doors and cargo. Keep the hatch and ladder approach usable from both sides. Preserve the ketch doorway and berth access. Avoid substituting a wider fixed corridor.
3. Keep `game/stowage.gd` and `game/deck_passage.gd` coordinated. Respect real crate and barrel footprints, headroom and the physical hand-loading system. Test with packages placed where the shelves used to be. Keep the cargo physics coordinate offset separate from player movement. Avoid invisible blockers and floating cargo. Do not restore legacy shelf slots.
4. Apply the same valid-floor rules during walking, passage transitions and loading saves. Preserve a valid saved position, including one near a hull side. If it is obstructed, recover to the nearest reachable clear floor in the same compartment. Avoid moving the player through a wall, snapping back to the center or disturbing cargo. Preserve existing save compatibility.

## Acceptance and handoff

Test all seven vessels in the exported build. For each enclosed hold, walk to both sides and both ends while empty, partially loaded and heavily loaded. Test carrying and setting down freight, approaching and leaving stairs, opening and closing the hatch, stepping around cargo, walking diagonally while underway and reloading a save near either side. Verify the sloop locker, ketch cabin and open shallop separately. Confirm the original collision, grounding, fishing mounts, lanterns and LOD transitions still work.

Run the existing cargo and hold regression tests, including `qa/cargo.gd` and `qa/hold_watch.gd`, and add regression coverage for off-center walking and save restoration. The art package's 480 empty-hold shape checks do not test player traversal. Provide a per-ship pass/fail table, a short in-game walkthrough of empty and loaded holds, the exact tested commit and Windows ZIP, and a list of outstanding issues. Report RX 580 frame times only if measured on that hardware. Keep the previous playable build available for rollback.
