# Port Royal Atlantic 0.6.4 Playtest 8

The Windows owner build combines the worldwide game, the previous chart and equipment corrections, inland navigation changes and the confirmed cumulative Atmosphere Forge 1.8.0 kit. It uses the usual Port Royal Atlantic save directory. Extract the complete ZIP to one folder and start `PortRoyalAtlantic.exe`. Choose **Continue** for the last active career or **Load Game** for a specific snapshot. You can use **New Game** for a separate testing career.

## Changes and reproduction

- At an inland lock, approach the entrance facing into the chamber at the helm. Press **F** to request passage. Sail in, bring the whole hull inside, stop near the centre and press **F** to cycle the water. The exit gate opens on completion. The Welland flight passes through three consecutive chambers. A manual save retains which gates are open and the progress of a cycle.
- Scup and Black sea bass can be caught in temperate Atlantic coastal waters. Fish quotes use the buyer's region, demand, preservation and catch origin. The same quote appears at the provision counter and on the sale action. Catch records now support a complete collection milestone. Delivering a paid long-distance freight contract can earn a persistent trading milestone. The distance threshold and premiums in `game/career/trial_balance.json` are provisional.
- A clean rebuild accepts the verified 1.8.0 developer kit locally. The release runner fetches the pinned addon from the owner’s private build-input repository. The standalone weather example cannot serve as the game dependency.

Geirangerfjord and Nærøyfjord use the Natural Earth 1:10m ocean outline and NOAA terrain. Their game-scale fairways reach Geiranger and Gudvangen. New York’s original harbour, buildings and berth coordinates are preserved. The two East River crossings use the town’s local scale so the river passes the water side of the quays. See [Natural Earth](https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-ocean/), [the World Heritage site maps](https://whc.unesco.org/en/list/1195/maps/) and [NOAA Coast Pilot 2](https://nauticalcharts.noaa.gov/publications/coast-pilot/index.html).

## Owner acceptance audit

“Verified” applies to the stated test or observation. The owner's active career and physical Windows PC were unavailable during development. Check the accompanying exact-pack results for measured output and the build hash. Remaining visual and hardware questions are identified individually.

| § | Requirement | Implementation and evidence |
|---:|---|---|
| 1 | Development instructions | Based on the worldwide production source. Implementation and evidence are included with this candidate. |
| 2 | Developer ownership | The main game consumes Forge weather. Final building, character, clothing and landmark meshes remain specialist assets. |
| 3 | Confirmed improvements | Existing sail controls, wildlife, grills, charcoal, localized traffic and salvage stay in the game. Their prior acceptance is recorded in Playtest 7. Batch cooking and rare wildlife sightings did not receive a new exhaustive playthrough. |
| 4 | World geography | Rebuilt terrain and routing. Existing harbour coordinates match the previous bake. Named basin and strait checks and packaged multi-origin routing cover representative paths. Individual stretches of coastline still warrant visual comparison. |
| 5 | Great Lakes and connected waterways | Added 23 navigational sites. The packaged galleon ran 50 transits in both directions across all lanes. Soo has parallel passages, Welland 4–6 a twinned flight, and the St. Lawrence and Illinois systems are geographically distributed. The Calumet route now reaches the O’Brien chamber. Final detailed civil-works models and an owner helm review remain open. |
| 6 | Worldwide landmarks | Added 12 geographic placements, local asset loading, terrain registration and collision handling. The four bridge spans have individual clearance references. All seven hulls cleared the four bridge locations in both directions using collision fixtures. The same trials caught a struck pier and an obstructed mast. The East River spans follow New York’s local waterfront scale. Both Norwegian fjords have connected fairways to sea, and the six land sites have above-water ground. Final landmark meshes and visual approval remain with Blender and the owner. |
| 7 | Regional business names | The game retains 776 business names and 48 room variants. The room data and placed facilities have automated checks. A rendered sign-by-sign review across every port remains open. |
| 8 | Shipping clerk | The fittings check measures the animated clerk against its furniture in three ports. Full visual pose acceptance remains open. |
| 9 | Perched birds | Roof placement samples authored surfaces. Individual birds, toes and contact poses on every roof require visual review. |
| 10 | NPC lanterns | Seven hull rigs retain their lamp hardware. The previous two-renderer review measured night, daytime and reduced visibility. See the exact-build results for the renderer coverage repeated here. |
| 11 | Escort sale | The escort remains a service vessel. The civilian ship catalogue excludes it from purchases and imports. |
| 12 | Salvage hook | The existing rope hook, equipment view, frequency and rewards are retained. The hook’s appearance remains subject to owner inspection. |
| 13 | Freight labels | Disposable equivalent of 56 identical packages in two contracts checks the destination and lot, rejects wrong-port delivery, and verifies 588 silver of correct payouts. |
| 14 | Cargo capacity | Package counts and mass, free equipment and lantern ownership have regression checks. Licensed hulls have different capacities. Large-freight expansion remains outside this assignment. |
| 15 | Ship lettering | Fleet-wide stern regression checks the seven existing hulls. Decorative woodwork stays in the fleet. |
| 16 | Port markers | Discovery, visible port names and wrapped Pacific waypoints are implemented. The waypoint test includes save/reload. |
| 17 | Shoreline wash | Existing shore-depth swash and local audio gain run in the game. Owner listening and visual surf acceptance remain open. |
| 18 | Sailing physics | 525 combinations across seven hulls, five load arrangements, three winds and five sail angles. The radius column is a calculated steady-state value. |
| 19 | Weight and distribution | Hull trials and the career test exercise speed, trim, list, draft and distributed weight. |
| 20 | Port departures | Multi-origin routing, cast-off and Passage Fort wind checks cover distinct issues. Automated routes do not reproduce every manoeuvre a player can attempt against a quay. |
| 21 | NPC physics parity | 84 matched player/NPC steps compare the same hull, cargo and sail response. Local traffic checks separately exercise arrivals and retention. |
| 22 | Carried inventory | The game enforces a provisional weight limit. Overweight older inventories are retained. |
| 23 | Storage chests | Separate physical chests retain contents and weights. Overcapacity transfers leave both inventories intact. |
| 24 | Measurement units | Freedom Units and Metric settings persist. Mass stays in the same internal units. |
| 25 | Salvage capacity | Source inspection confirms a full bag leaves the recoverable sealed cask available while the player makes room. No adjustment to encounter frequency. An extended natural salvage encounter was not reproduced in this audit. |
| 26 | Regional fishing | Corrected and tested all 21 species against reachable regional populations, including the two coastal omissions. Inland water, season and depth influence selection. Actual water temperature is used when supplied by the weather interface. |
| 27 | Fish markets | Corrected the regional availability check, dateline distance and demand. The counter and individual sale use one payable quote. |
| 28 | Freshness | The career test advances time and checks remaining freshness through salting and storage. Spoiled fish have no sale value. |
| 29 | Salting barrel | Purchasable physical barrel, salt use, processing, remaining capacity, transfer and reload. Provisional quantities remain configurable. |
| 30 | Ship catalogue | Seven hull entries with regional selling yards, including the service-only escort. |
| 31 | Worldwide orders | Nagasaki–Boston import test covers payment, delayed arrival, wrong-port rejection and collection. |
| 32 | Grounding recovery | Recovery checks local depth, hull footprint, payment and freight preservation. A vessel clear of an obstruction cannot claim recovery. |
| 33 | Captain’s logbook | Stores endpoints, dates, distance, delivery IDs and earnings. Completed paid freight distance is now retained for qualifying voyages. |
| 34 | Achievements | The complete catch collection and long-distance paid freight milestones now exist. Wrong-destination, incomplete collection, persistence and duplicate handling are covered. Numeric thresholds and rewards await owner review. Historical voyages without enough retained detail cannot prove a past long-distance delivery. |
| 35 | Economy review | The offer export uses existing freight prices. Samples and provisional settings are separate from final economy approval. |
| 36 | Weather responsibility | The specialist simulation supplies weather. This candidate integrates its host effects and sound in the sailing game. A listener aboard ship now uses the nearest part of Forge’s sea-strike channel, enabling the close thunder bank and its correct travel time. |
| 37 | Temperature HUD | The weather tests query real hosted observations and the in-game status line in tropical and Bering conditions. |
| 38 | Winter clothing | Regional purchase, carrying, equipping and exposure response are implemented. The final wearable model is pending from Blender. |
| 39 | Accumulating ship ice | Per-patch deposits affect weight and distribution. The career test exercises asymmetric icing, draft, a local strike, melting and persistence. Winter observations also run through the game host. |
| 40 | Ice mallet | Purchased and aimed tool removes local mass and produces fragments and sound. Final hand-placement and impact audio approval remain open. |
| 41 | Town residents | Local time schedules and walkable work, shopping and home routes are present. Final specialist poses and art remain open. |
| 42 | Working crews | Existing nearby rigs use helm, lookout and sail stations. Final role-specific Blender animations remain outstanding. |
| 43 | Local ship traffic | Nearby ships keep their state while in range. Local simulation and drawing avoid a fleet of fully simulated distant ships. Local traffic output records retention and transitions. |
| 44 | Careers and saves | Independent careers and manual slots. Directory enumeration now opens the normalized career path. Disposable profiles were used for testing. |
| 45 | Timed autosave | Normal game startup can exercise the actual 30-minute timer, capture memory, verify a protected manual snapshot and reload. See the platform and duration in the test receipt. |
| 46 | Save compatibility | Existing field formats retained. Missing inland state defaults to idle. A saved cycle restores its chamber, direction and progress. Synthetic older inventories and freight were tested. |
| 47 | Frame pacing | Rendered timings describe the software renderer used. Stable 60 FPS on the i7-4790K, RX 580 8 GB and 16 GB DDR3 needs a run on that machine. |
| 48 | Navigation chart | The previous chart correction caches pin drawing. Repeated zoom, pan and redraw measurements cover the chosen scene. Owner GPU statistics remain open. |
| 49 | Extended stability | Short headless cycles measure orphan nodes and memory. The accompanying test receipt states the duration and result of any additional rendered watch. |
| 50 | Forge 1.8 integration | Confirmed local kit with seasonal cyclones, Bering observations, Night Watch and 11 thunder recordings in the actual game. See the test receipt for deck visibility, sea response and capture coverage. |
| 51 | Audit | Every numbered report section appears here. Remaining dependencies and review gaps are identified by section. |
| 52 | Testing | Tests identify source inspection, engine/pack checks, rendered runs and hardware limitations. Review the exact build receipt before treating a feature as accepted. |
| 53 | Windows publication | The owner ZIP contains the complete executable and game pack. GitHub hosts the checksum-verified game dependency in the owner’s private build-input repository. A native Windows startup and real-time autosave run precede release. |
| 54 | Final quality | Provisional settings remain editable. Expanded cooking remains on hold. Owner hardware, art and visual acceptance are outstanding wherever indicated. |
