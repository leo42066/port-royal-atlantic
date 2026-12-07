# Port Royal Atlantic 0.6.4 Playtest 6 · Revision 1

Choose **Continue** to resume an existing voyage. **Load Game** shows separate careers, manual saves and autosaves. F5 creates a manual save. The game saves on docking, completed freight contracts and a 30-minute real-time interval, keeping the latest three autosaves per career. Each career also has a current resume file and a backup. Prior releases’ save files remain readable.

The shipyard no longer sells the 300-silver ketch refit or starts escort assignments. Earlier purchases added eight water and allowed the player to borrow a naval hull. Existing silver, supplies and ships carry forward. A captain currently aboard an old commission can still reclaim their merchant ship.

Physical freight identifies the commodity, delivery port and contract in its handling prompt. The manifest shows loaded freight weight, handling reference weight and package slots. The slot count is the actual freight capacity. Settings → HUD switches between Freedom Units and Metric.

The Great Lakes, Illinois–Mississippi system, St. Lawrence and eastern Gulf of Finland use surveyed water outlines and game-scale pilot channels. Nine wharves were appended to the port list. The build checks four-way water connectivity within each basin, worldwide traffic routes against physical terrain, and both directions of the traffic approaches. The pilot now surveys every 12 m vertex of each 96 m navigation cell inside the detailed coast and harbor patches. Plotted shortcuts traverse every crossed cell, including corners. The pilot channels are widened for the world grid and omit individual lock operation. Small Pacific island outlines from Natural Earth were added to the terrain. The regional Pacific island audit remains open. The Panama chart now traces the current coastal tiles, eliminating long lines from obsolete terrain outlines.

Each port has four named waterfront businesses. The St. Augustine provision-shop signs read Pelican & Palm Mercantile. Existing clerks’ books and bird perches use measured model surfaces. Traffic ships have two warm oil lamps mounted at the surveyed bow and stern positions, with distant visibility controlled by daylight and local visibility. The salvage hook has a forged curve, an eye and a continuously swept rope. Shallow-water run-up and foam follow the same displacement used by buoyant objects. These visual changes need a player review at sea, particularly the surf on a dark beach.

The original cooking system continues to operate. Weather, sky and thunder development belongs to Atmosphere Forge. Character models, crews and living-town animation belong to the Blender modeler. Other open items include a replay with the player's own St. Augustine save, ship-by-ship harbor pilot behavior, long-run map performance on the RX 580, the broader geography audit, and approval of expansion balance.

## St. Augustine departure check

A controlled run used the same Atlantic merchantman with 0, 28 and 56 canvas crates at 85 lb each. Wind was fixed at 7 knots from 081°. In the first 30 seconds after casting off the ship moved 65.0 m empty, 60.0 m with 28 crates and 55.1 m with 56. The exact wind, heading, ship and cargo arrangement from the reported voyage are unknown.

With 56 crates aboard, 90 seconds in open water at 35°, 60° and 90° to that wind produced 0.53, 2.97 and 5.41 knots. The empty ship made 0.57, 3.14 and 5.71 knots on those headings. All three loads used the same sail model, full canvas and adjusted sheet trim. The actual cargo mass for the 56-crate case was 2,159 kg. See qa/augustine_load.gd to repeat the run. NPC pilotage still has a short minimum-speed rule during its final approach and departure. No change to traffic density or general sailing pace was made in this build.

## Economy review

Review/Economy in the ZIP contains the seven hulls, purchase prices, slot capacities, provisions, equipment, chests, current and legacy fish prices, starting market quotes and one reproducible freight board per port. Hull speed columns are equilibrium targets at 10 knots of wind with full canvas, ideal trim and beam-on wind. They compare an empty ship with its existing handling reference load. Freight earnings assume a steady 6 knots over the plotted course. Loading time, port handling, tacking, current weather and market changes affect actual hourly earnings. Existing balance values are presented for review.

## Reference data

The bake uses NOAA ETOPO1 alongside the existing detailed Americas field. Inland and coastal outlines use Natural Earth 1:10m lakes, river centerlines, ocean and minor islands. Short pilot passages complete features too small or discontinuous at the navigation-grid scale. [Natural Earth physical vectors](https://www.naturalearthdata.com/downloads/10m-physical-vectors/) · [NOAA ETOPO1](https://www.ncei.noaa.gov/products/etopo-global-relief-model/etopo1)
