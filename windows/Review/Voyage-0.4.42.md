# Port Royal Atlantic · Voyage test record · 0.4.42

December 5, 2026. This is a playtest candidate following 0.4.41. It contains the full game. Extract to a new directory and start PortRoyalAtlantic.exe. Back up your career before switching builds. The game's save directory remains shared across installations.

The numbers below come from the packed game under Godot 4.7.2 on Linux with disposable careers. The Windows ZIP contains the same PCK alongside the Windows runtime. Rendered frames came from OpenGL Compatibility through Mesa llvmpipe. There was no RX 580 or native Windows machine in this test. Scripts advance isolated fixtures, including some with larger time steps. The playable game still runs its usual clock. The original fishing code, cloud model, rain preference, map dimensions, cargo settling and player speed model are unchanged.

## 1 · Chart

**Cause.** Changing the destination retrieved the route between the last port and the selected port. A cursor advanced along that route, leaving the starting vertex at the last port. The gold line and the closest leg could disagree with the actual heading needed after a detour.

**Change.** Each destination has a direction field computed from the game's surveyed depths. The 24 m grid avoids disconnected water and diagonal corner cutting and penalizes shoals. The route follows that field from the ship and straightens legs with clear water. Its first point tracks the ship every update. Moving sufficiently off course, reaching a turn or choosing another port replans the course. The chart reports the next-leg bearing clockwise from north and the sum of the remaining legs divided by 1,852. Custom marks are player instructions and can cross land. The ship can move with the chart open. A missing surveyed path is labeled. A direct ETA from remaining distance divided by current knots assumes those knots are maintained along the route. Tacks, leeway and calms add time.

**Reproduction and result.** Start at Charles Town, sail offshore, choose St. Augustine and then another port. Save on a tack, resume and reopen M. At chart position (−5800, −32600) the old origin was 2,820.37 m away. The new origin was 0 m away, with 226° to the first turn and 3.45 nm remaining. All 17 selections from that point produced paths over surveyed cells. Traveling 100 m on the first leg removed 0.054 nm. The save check restored destination, position, distance and bearing. In a second test, a scripted sloop used the playable physics for 3,545 s, made 35 tack decisions, resumed during the passage and ended 0.089 nm from the destination. The ground track was 8,458 m vs 8,495 m integrating forward speed. Origin error stayed zero. This run stopped on approach. Test the final berth manually. The grid is a pilot aid and does not guarantee deep-draft clearance at every tide or cover every possible departure.

## 2 · Traffic

**Cause.** The old fleet already traded between ports. Most repeated Atlantic sailings favored one corridor. A fixed 72 m triangle wave controlled lateral position, a separate direction controlled the bow even where lateral motion was suppressed, and all vessels used the same sheet setting. Turns could reverse instantly.

**Change.** 53 scheduled sailings cover regional and long-haul lanes within the available western Atlantic map. Existing saves gain missing sailings. NPCs sail a depth-surveyed track, sense local wind, steer into alternating tacks with a rate limit, and carry speed through turns. Tack width depends on the water ahead. Speed responds to load, wind angle, canvas and hull type. Sheets use apparent wind and the player's optimum trim formula. Bow and stern lanterns follow local night. Motion between simulation samples is interpolated. Voyage and cargo state persist. The fleet uses a simplified sailing model with a minimum drive on confined approaches. No eastern Atlantic ports are present.

**Test.** Follow a vessel on an opposing course, especially near a lane bend at dusk. In a controlled 800 s headwind test one NPC tacked ten times, reached 3.41 m/s and stopped in a calm. The largest measured difference between bow and travel direction was 3.67° at half-second sampling. The 8½-hour Port Royal–Port Morant–Petit-Goâve–Jamestown replay counted multiple offshore encounters and verified both lamp states. These are proximity and line-of-sight samples. They cannot predict how many ships a person will notice. Tight bends, shallows, close pass behavior and trim on each rig remain human checks.

## 3 · Coast

**Cause.** All occupied terrain tiles were eligible out to a fixed 9.5 km, regardless of height. The chart error made distance estimates from the last port especially misleading.

**Change.** Terrain passes below the modeled sea horizon gradually. Eye height and elevation determine how much remains visible. The model uses a radius of 127.42 km for this compressed world, blending beyond 1.55 km to retain local banks. Water uses the same surface offset so distant land leaves no hole. A tile is culled if even its highest surveyed point, with clearance, lies below the horizon. Local collision is unchanged. Buildings and vegetation keep their existing shorter streaming distances. No global fog or scale change.

**Test.** Compare [0.4.41](Voyage-Images/before0.jpg) and [0.4.42](Voyage-Images/after0.jpg) from the same offshore position. Watch the first visible ridge from the helm and a higher lookout while closing on land. The three-pose 640 × 360 software-rendered comparison used 10 warm-up frames and 25 timed frames per pose. F12 was excluded. The first two poses face opposite ways from one position. Differences in traffic can change primitive counts.

| View | Terrain tiles before → after | Median frame time before → after | 95th percentile before → after |
|---|---|---|---|
| Offshore A | 599 → 0 | 101.2 → 106.8 ms | 113.8 → 154.9 ms |
| Offshore B | 599 → 0 | 110.5 → 114.9 ms | 125.6 → 155.5 ms |
| Approach | 910 → 155 | 111.6 → 100.9 ms | 137.6 → 130.5 ms |

The tile reduction is repeatable. Frame times are noisy and do not establish a general speedup. Check the RX 580 at regular play resolution. The horizon model is a visual approximation. Test steep islands and lookout transitions for visible seams.

## 4 · Ocean

**Diagnosis.** The large normal map repeated at fixed intervals. Whitecaps were gated strongly by the same analytic swell phase, so distant patches could brighten at once. Depth-based contact foam could also appear offshore. The exact reported sweep has not been isolated to a single cause.

**Change.** Blend three independently offset samples across a triangular lattice with continuous weights and stable mip derivatives. Breakers depend on local irregular wave groups, small-scale slope, wind energy and the water surface. Shore contact foam is confined to the shelf. Hull sampling, solar and lunar highlights, weather coupling and reflections remain. [Real breaking waves](https://commons.wikimedia.org/wiki/File:Waves_of_the_sea_(Video).webm) informed the timing and breakup of white water. That reference covers surf.

**Test.** Hold a fixed view offshore and observe at least two of the former sweep periods. The renderer produced 73 frames over 18 s at a fixed eye. Sampled frames showed no obvious broad white band in this condition. This is limited visual evidence. Recheck gale, rain, low sun and long moving views on your GPU. Realism and the reported intermittent sweep remain open for player review.

## 5 · Whale

**Cause.** A sinusoidal translation moved a rigid body, with little pitch and a very small separate fluke rotation. **Change.** Retain the existing hull-shaped body mesh, deform the spine, pectorals and flukes together, and use distinct poses for two breaths, arched dive and tail clearance. A rare breach has a rising arc, roll and impact spray. There are surface rings and a timed blow. [Humpbacks in Boston](https://commons.wikimedia.org/wiki/File:Humpback_whales_in_Boston.webm) provided a motion reference. Water displacement is represented visually with wash and droplets. The whale does not change the ocean physics.

**Test.** Observe a whale off the bow through its entire encounter. The actual renderer captured separate [surface](Voyage-Images/whale20.jpg), [dive](Voyage-Images/whale24.jpg) and [breach](Voyage-Images/whale19.jpg) poses. The fixture forces the rare pose for inspection. The mesh topology is unchanged. Perceived weight, spray and breath timing in a spontaneous encounter still need review.

## 6 · Ship fittings

**Causes and changes.** One percentage-based grill position intersected nearby fittings on six hulls. A mesh survey selected separate offsets on all seven hulls. The compass removal had retained two furniture surfaces including the support assembly. Removed the remaining assembly. Reassigned timber to moving hatch panels and preserved identified metal hardware. The hatch material path used several imported finishes, but the exact reported white face has not been positively identified. Flame motion was under a millimeter with very slight light variation. Flame bend, height and the warm light now share a varying draft, while lamp mounts stay fixed.

**Test.** Inspect the grill, open and close the hatch with V, then light a lantern at night and look at its reflection on the deck. The probe found zero triangle-edge intersections in the cooking volume across the seven hulls after the move. Companionway and lamp interaction tests passed. This does not prove every view of every fitting is clear. Please identify the hull and door if the stripe persists.

## 7 · Crates

**Cause.** The quick quarter-turn key accepted only barrels. **Change.** T also sets crates on their side. Q/R controls yaw, Shift + Q/R pitch and Ctrl + Q/R roll. Placement still uses physical cargo, and its resting behavior is unchanged. **Test.** Pick up a crate with G, press T, set it down and stack two more. The sideways stack test checks three crates at rest and underway and removes the bottom support to ensure the stack can fall. Check reach and hand orientation during a manual unload.

## 8 · Charles Town

**Diagnosis and changes.** The shared facade shader classified material from paint color, allowing door timber to receive brick detail. The receiving entrance now has a timber region. A separate awning overlapped the built-in porch. The sign sat behind its fascia. Dock planks and pile ends crossed the paved approach. Removed the redundant awning, placed the sign on the fascia and ended the timber where it meets paving. A planter shared space with a signpost, and foliage extended into adjacent furniture. Moved the pot, shortened stems, shaped the leaves and seated the props lower. Widened the structural footprint survey to include low porch members and raised the support cap.

**Test.** Walk from the pier to Receiving A, then around the porch and planters. See the [rendered Charles Town entrance](Voyage-Images/warehouse.jpg). The existing ground-burial test already passed before this patch. The updated audit sampled 121 points per foundation across 6,752 buildings, including 345 in Charles Town. A buried base does not prove that every individual post meets its cap. The precise reported protruding board, planter and unsupported porch still need a location match. Shared changes apply throughout the ports.

## 9 · Freight board

**Status.** The suspected reroll did not reproduce in 0.4.41 over ten consecutive reloads. Offers, serials, quantities, rates, destinations, urgent windows, expiration and RNG state already persisted. A legitimate 45-minute refresh can coincide with a reload. A newly generated board could also exist in memory until the next write. Opening the desk now saves the displayed state immediately.

**Test.** Record the rows, close and reload before expiry, then repeat after expiry. The new test compared the entire board dictionary across ten saves and reloads and separately advanced the economy past expiry. Rows persisted until expiration and then renewed. There is no confirmed exploit to declare fixed.

## 10–11 · Floating barrels and rope hook

**Diagnosis.** Deep water was already eligible, but a long timer, exclusion zones and a wide lateral distribution made encounters easy to miss. **Change.** Eligible sailing time drives a randomized wait. The cask appears ahead in navigable water, rides sampled wave height and slope, and drifts with wind. Only one is active. A missed cask is removed beyond 560 m or on returning to port. An old career's remaining wait is migrated. The 8½-hour Petit-Goâve–Jamestown replay with seed 442 spawned 17 casks. That is one run, not a guaranteed rate.

**Play.** Buy the rope hook for 8 silver at Provisions. Leave the helm with E and press K with empty hands on deck. Aim within about 22 m, left-click and hold to haul. Right-click cancels. The throw has a small amount of aim assistance, a finite rope and a wave-following tip. A successful catch becomes a physical sealed cask in your hands. G sets it down and F opens it. Close, slow recovery by hand remains available. The hook is reusable. An interrupted cast does not persist as a taut rope across reload.

**Test.** The shop charged once, duplicate purchase was rejected, cancel cleared a throw, and the hook caught a cask 14 m abeam while the ship advanced at 2 m/s. Hauling transferred it to cargo, then saving and reopening yielded the expected four bait. The long replay exercises spawning. The recovery fixture is separate and controlled. Test missing, outrunning the line and retrieving from a rolling ship during the next sail.

## 12 · Charcoal

**Cause.** A full grill used to hold 600 seconds and spent time only while cooking. A 60-second fish could consume exactly 10% of that capacity. Concurrent grates already shared active time. **Change.** One measure adds the approved 1,200 seconds, up to 4,800 seconds. Light it explicitly or queue food to ignite automatically. Once lit, time continues with no input or with blocked outputs. All grates share the clock. Fuel exhaustion pauses unfinished food. The menu shows minutes and seconds. Saving preserves fuel and ignition. Old saves retain their fraction of full capacity. Paused gameplay and time away from the game do not consume fuel.

**Test.** Start with 60% (48 minutes), queue eleven 350 g chub mackerel. Four grates finish in three minutes with 45 minutes remaining. One grate finishes in eleven minutes with 37 minutes remaining if the first eight outputs are collected immediately. Tests also exercise idle burn, save/resume, exhaustion during a fish and refueling. Stacked output has an eight-item limit per grate.

## Repeating the checks

Use an isolated save directory. Run the scripts in qa with the Godot 4.7.2 editor executable and the exported PCK. The Windows release template launches directly. It does not support the editor's path override. For example, from the repository root with a disposable Linux profile run

```sh
XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --main-pack build/windows/PortRoyalAtlantic.pck --script "$PWD/qa/passage_442.gd"
```

Use helm_442 for the playable physics passage, shipping_traffic and pilot_traffic for fleet behavior, fittings_probe and structure_watch for geometry, sideways and hold_watch for cargo, and angling and reel_watch for the original fishing fight. offshore_watch, crest_watch and sea_frames require a display. Set SHOTS to an existing directory prefix for frame output. Godot emitted resource cleanup warnings at process shutdown in both versions. They are not evidence of a measured in-voyage leak.
