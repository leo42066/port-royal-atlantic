# Americas playtest · 0.5.0

December 5, 2026. This prerelease expands the 17-port game to 49 ports. Choose a starting wharf through New Career or continue a previous voyage. The original Atlantic save stays untouched. Once the expansion has saved a career, Continue uses that separate file. A new career replaces the expansion career. Back up the whole Port Royal Atlantic user folder before a long trip.

## A first voyage through Panama

Start in Colón and select Panama City on the chart. Cast off and sail to Gatún. Within about 100 metres of the entrance, face the gates at the helm and press F when the keeper offers the line. If the lane is occupied, wait outside with the anchor down. The keeper lowers the sails and takes the boat through that flight. Walk the deck or check stores. Opening the chart, inventory, chest or grill leaves the tow running. Pausing stops the clock. At the exit the keeper holds the boat. Return to the helm, press E to take it, then F to reclaim the line. Raise sail with W and trim for the next stretch. Repeat at Pedro Miguel and Miraflores. The reverse trip works the same way. The boat stays under player control between flights.

There are six chambers each way. Each of the three rising chambers takes 3 minutes 31 seconds of active gameplay from sealed gate to level water. Each descent takes 60 seconds. Gate operation, towing, queues and sailing add time. The reference is in the timing alone. A player can take as long as they wish at the exit. Three local NPC vessels work the two sets of lanes. They follow a controlled approach in the canal. Offshore merchant traffic uses wind, heading and tack logic. The two groups simulate different journeys. A merchant from a distant port does not yet retain its identity through a complete coast-to-coast lock transit.

## What changed in the world

The chart extends through Central America, along both coasts of South America and into southern Chile and Argentina. The original 17 port identifiers and existing time progression remain. The added ports inherit the working freight office, yard, provisions and receiving rooms. They use adapted town plans, materials and vegetation from the existing game. They have distinct approaches and positions. Bespoke architecture, landmarks and regional ship rosters remain future art and design work. The canal is a compressed fictional adaptation with timber gates, masonry, a keeper, tow line, changing water levels and raised connecting waters.

The first grading pass cut through some streets. The new grade follows road and building footprints and preserves a deep departure from the berth. Walking bounds include street ends. A channel that took one traffic lane over a shoal was removed from the schedule and replaced with a clear port pair. The coastal atlas uses 12 m near tiles, 48 m distant relief and 48 m routing in the extension. The original fine route survey is retained for local Atlantic navigation. Fine coastal inlets and individual shoals are approximations.

## Wind findings

The earlier Forge grid reached its southern limit around 8.6° N. The game now supplies twelve months of wind and temperature for the Americas, retaining overlapping samples. Southern latitude contributes to pressure belts. Weak cores evolve while a vessel is stationary. Gust translation uses a steady drift, eliminating the growth of sudden changes caused by multiplying a varying velocity by total career age. These are regional overrides in the game. The standalone worldwide Forge update is in separate development. The rain probability control remains available.

A first expansion pass had a 4.01 kn maximum one-second vector change in 1,776 moving comparisons, with 36 changes above 2 kn. A weak station off Brazil stayed below 2 kn for 90 minutes at consecutive minute samples. After the weather fix on the same routes, the maximum was 0.64 kn, with zero changes above 2 kn. After final harbor rerouting the maximum was 0.46 kn. Eight final observations began below 2 kn. At those particular stations the longest follow-up below 2 kn lasted seven minutes. A separate fixed Jamestown station experienced a 17-minute light spell over 8½ hours. These are sampled scenarios. There is no hard duration cap or guaranteed minimum wind. A strong wind on the bow will still require tacking.

## Verification

Tests ran against the assembled Windows game pack with the Godot 4.7.2 Linux runtime. The game clock in the shipped build runs normally. Tests step the simulation directly. See Americas-results.txt for measurements and seeds. Use a disposable user directory for every test because several scripts create careers.

| Check | Reproduction |
| --- | --- |
| Seasonal route winds | Run qa/americas_wind.gd for 13 routes in two seasons and three seeds, then eight 30-second reaches using the boat physics. |
| Wind continuity | Run qa/americas_air.gd for 37 routes, four positions, three seeds and four career ages. Follow each weak sample at a fixed location. |
| Sailing during passage | Run qa/americas_passage.gd with WIND_SEED set to 1691, 17 and 9821. The rudder and trim are controlled between keeper handoffs. The test begins offshore of the first gate and ends clear of the last. |
| Locks and traffic | Run qa/panama.gd for chamber timing, sealed gates, water level, saves mid-lift and a player-controlled exit. Run qa/americas_keepers.gd for three hours of NPC scheduling, exclusive and concurrent lanes, tow in zero wind, menu and pause checks. |
| Ports and traffic | Run qa/americas_ports.gd, qa/port_walks.gd and qa/americas_lanes.gd. The depth test follows NPC lane centerlines at intervals up to 12 m. The street test walks individual streets and approaches separately. |
| Atlantic regressions | Run qa/outbound_tacks.gd, qa/voyage_weather.gd and qa/pilot_traffic.gd. Compare both banks with the channel center. Close bank contact can still stop a hull. |
| Existing saves | Run qa/americas_resume.gd first against the released 0.4.42 pack and then the expansion pack in the same disposable profile. Check location, time, vessel, expanded market count, new save and original file hash. |

Example command from the repository root with an isolated Godot user directory on Linux.

```bash
XDG_DATA_HOME="$(mktemp -d)" godot --headless --main-pack build/windows/PortRoyalAtlantic.pck --script "$PWD/qa/americas_passage.gd"
```

The captures are from the game in Compatibility rendering. The overhead view uses a review camera. A Forward+ software run produced an approach image and was killed during further capture. Native Windows, RX 580 frame pacing, all seven hulls through every gate, crowded queues, long manual coastal voyages and the subjective sound mix still need player testing. The new offshore audio was checked for trigger range, stream loading and cooldown persistence. Several test scripts report resource allocations at process shutdown, also seen on the previous pack. Passing a scripted route does not guarantee every wind seed, tack, berth or coast. The current game has no multiplayer.

## Rebuilding

Use tools/build.py as in the repository README. The baked game data is included. Regeneration is optional. In an input folder place Natural Earth ne_10m_land.geojson as land.json and the NOAA ETOPO1 grid-registered ice surface binary ZIP as relief.zip. With NumPy, SciPy, Pillow and a C++ compiler run tools/americas.py, tools/americas_offshore.py, tools/americas_quays.py and tools/americas_routes.py in that order, passing the same input folder to each. To regenerate regional weather data use tools/americas_wind.py with h5py and the three input files documented in handoffs/weather. The pinned Forge package must have been unpacked by a normal build. Run tools/build.py again after changing baked files.
