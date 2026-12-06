# Nearby merchant traffic in 0.6.4 Playtest 4

The game keeps a map of shipping lanes. It schedules merchants in the waters around your ship and includes dock traffic while you are ashore. At most four voyages are active, including vessels temporarily outside the usual range. Static harbor scenery and the separate Panama lock operation are unchanged.

## What you should see

The opening scene can include a ship at a working berth and an incoming ship. During a trip, new ships enter on nearby lanes outside the horizontal field of view, roughly 0.65–1.75 km away in playable meters. The game checks the current lens, including zoom. It waits if there is no suitable position. Busy lanes can carry more traffic than empty ocean. Captains use the existing wind, sails, tacking, dusk lamps, berth queue and departure maneuvers.

Keep within 2.1 km of a merchant and it can sail the whole trip with you. Looking away has no effect on its identity. After 100 consecutive seconds farther away it leaves the simulation. Returning inside the radius resets that clock. A distant ship can disappear if you keep watching it through the glass beyond both limits. Retired voyages release their dock and trade reservations. Undelivered NPC goods go back to their origin. A new voyage can use the same hull design.

Lane geometry is indexed once during loading. The controller searches neighboring map cells when a spawn is due. The seven hull types have two reusable models each, prepared during loading. Unassigned models are hidden and have processing disabled. Idle models occupy memory. There are no captains, weather samples, sail updates or cargo reservations associated with them. Local saves retain each ship's progress, departure timers, reservations and the random sequence. Older saves keep the closest eligible ships within the local and hull limits when first loaded. Back up your career before testing or switching builds.

## CPU measurements

Linux headless Godot 4.7.2, same game assets, 36,000 steps per location, fixed 60 Hz. The probe measures time inside traffic scheduling and hull interpolation. The old pack contains Playtest 3 source. The new pack uses the Playtest 4 traffic changes. Each includes model activation and wind sampling. The camera is omitted in this timing probe so every eligible spawn can proceed. The field of view was tested separately. Timings vary on shared hardware. Initialization and renderer costs fall outside the measurement.

| Position | Mean ms, P3 → P4 | 99th percentile ms, P3 → P4 | Peak active, P3 → P4 |
| --- | --- | --- | --- |
| Away from lanes | 0.3847 → 0.0011 | 1.006 → 0.003 | 295 → 0 |
| Offshore near the Charleston passage | 0.3387 → 0.0521 | 1.004 → 0.346 | 295 → 4 |
| Port Royal | 0.3686 → 0.0506 | 1.010 → 0.356 | 295 → 4 |

The old controller already limited rendered ships. It continued simulating distant captains. In the coastal test the old controller displayed zero merchant models, and the new controller displayed up to four. Drawing nearby ships still has a GPU cost. These timings establish a CPU saving. The cause of every reported hitch and sustained 60 FPS on the i7-4790K and RX 580 remain unverified. Use Log-Voyage.cmd to capture frame times on that PC. Sailing physics, weather, ocean resolution and wildlife settings are unchanged from Playtest 3.

## Checks in the game

- The initial controller produced a berthed merchant and an inbound one at each of 185 port positions. A simulated hour stationary at Port Royal saw the initial departure and four distinct arrivals.
- An observer followed one hull at 32 m from Port Royal to Passage Fort for 1,606 simulated seconds through docking. Two 98-second absences separated by a return kept its identity. A continued absence across a save and reload retired the voyage after the grace period.
- Across 48 camera headings at two lens settings, all 96 successful spawns were outside the camera frustum. The spatial query also found lanes across the world seam.
- A seeded 8½-hour route sampled at 30-second intervals from Port Royal via Port Morant and Petit-Goâve to Jamestown counted 17 distinct offshore ships within 350 m and 39 within 1,050 m with a sampled clear sightline. The test checks dusk and daylight lamps. These are opportunities for sightings with an automated observer. Camera direction, weather and speed will affect actual sightings.
- A Playtest 3 save containing 295 merchants and 16 player packages loaded with the nearby merchant preserved. Player cargo, board, money, hull, location and clock matched. All port stocks plus goods in transit and inbound reservations balanced. A native local save retained the grace timer, IDs, berth claims and spawn clock.

Run qa/traffic_cost.gd against each pack for timing, qa/local_traffic.gd for residency, qa/merchant_queue.gd for the dock queue, qa/pilot_traffic.gd for heading and wind, qa/shipping_traffic.gd for the sampled route, and qa/world_traffic.gd for lane clearance. Use Godot with --headless --fixed-fps 60 --main-pack and an absolute --script path. Use a disposable user profile for all save tests. For qa/traffic_import.gd set STAGE=old with the previous pack, then unset STAGE and run with the current pack in the same disposable profile. Automated checks advance the simulation directly. Normal play uses the established clock.
