# Port Royal Atlantic 0.5.2 | Harbor life playtest

This build keeps the 49-port map, Atmosphere Forge 1.4, rain slider, player sailing controls, cooking and fishing. The scope is the traffic, salvage, lanterns and whales. You can continue an existing career. Keep a copy of your save before trying a prerelease. On Windows, extract the whole ZIP into a new folder and launch PortRoyalAtlantic.exe.

## What to try

- Start at Port Royal. A new career includes a sloop preparing to depart for Passage Fort. Watch it cast off after about 85 seconds of active play, back clear, swing its bow, set its sails and leave. Match its speed and follow it into the next harbor. A continuing career retains its own fleet schedule.
- At dusk look for warm lights at both ends of a passing merchant. Watch a lit lantern up close on your own boat. The wick stays attached and the light on nearby wood varies with the flame.
- On a long passage scan ahead and a little to either side. Use the existing hook, or approach slowly and press G in reach from the deck. Open the sealed cask with F. You can also stow it for later. Sailing past it is a meaningful choice. It leaves the world after you pass beyond spotting range or tie up.
- In deep water, watch for the blow and low rolling back. Wait for the flukes before looking away. A smaller share of encounters end in a breach and a broad splash. The review video uses controlled encounter times to show both.

## What changed

The former merchant motion tracked a station on a route with a lateral offset. Moving the station through a corner could move a hull across its heading. Each vessel now holds a position, bow, speed, sail trim and hoist. The pilot integrates travel along the bow, steers with a limited turn rate and tacks against the local Forge wind. The wind response and target speed calculations are shared with the player. Near a berth, the pilot uses a slow assisted maneuver, furls sail, draws alongside on lines, waits and backs out before turning. A harbor reserves its working berth for one moving merchant at a time.

We surveyed 80 service and hull combinations in both directions. Of 160 assigned endpoints, 106 use the inside of the T and 54 use side piers. Twenty harbors needed a side pier extended to navigable depth. The player's landing stays available. Philadelphia needed a connecting route through the estuary. This is a small change to the existing facilities within the same map. The separate Panama lock convoy keeps its existing keeper and timing.

A hard cut at 1,050 m used to discard nearby models. A merchant now becomes visible within 1,750 m and keeps the same model while you remain within 2,100 m. Outside that radius it has 100 seconds of grace. Returning resets the timeout. Once released, the hull and lights stop rendering while its voyage continues at a cheaper update rate. Returning within sight restores the same merchant at its current position. The voyage, including mooring phase, survives saving. Supplemental lights fade with local solar elevation.

Salvage uses a separate saved random sequence. Passage time accrues while moving in navigable water, clear of the immediate berth and outside lock operations. The next opportunity has a variable interval averaging about 52 minutes. When due, a cask is placed in water along the current course, 65–145 m ahead, up to 23 m either side. We keep one active cask at a time. It rolls with the wave slope and drifts in the wind. The sealed contents are drawn once. The existing recovery and cargo systems carry them through to opening.

| Contents | Chance | Contents per cask |
| --- | --- | --- |
| Empty | 12% | Nothing |
| Rations | 27% | 1–3 |
| Drinking water | 30% | 2–6 drinks |
| Bait | 21% | 2–6 |
| Silver | 10% | Every integer from 1 to 100. Each successive amount has 95.8% of the probability of the preceding amount. |

The wick carries a tapered flame with a blue base, warm core, wavering tip and irregular pulse. Its light varies in step with the flame. Each fixture has its own phase. The working light retains the selected 4× setting. We corrected the order in which the sea, flame and glass are drawn so the water cannot obscure the fire inside the housing.

The new humpback is an original, approximately 14 m model with a knobbled jaw, long pectoral fins, a flexible tail stock and paired, scalloped flukes. Its articulated sounding dive slows as the tail lifts. Wave height at the tail determines the touchdown for the wash and spray. A separate breach animation is selected on 10% of whale encounters. [NOAA's humpback reference](https://www.fisheries.noaa.gov/species/humpback-whale) and [photographs](https://www.fisheries.noaa.gov/gallery/entangled-humpback-whale-response-january-2022) informed the proportions and fluke markings.

## Verification

Automated tests load the rebuilt playable pack with Godot 4.7.2 on Linux. Times below are simulation time. The review film uses controlled cameras in the game and scripted encounter starts. It is silent. Docking is shown at 3× speed. A sequence labeled sunset time lapse compresses the changing sky to show the lights coming on. The other clips are at normal speed. The game clock itself is unchanged.

| Check | Observed result |
| --- | --- |
| Full service routes | All 160 directed trials berthed, totaling 528.27 simulated hours. Peak 9.15 kn. No sampled hull center on dry land, sampled every 8 seconds with 2-second integration. These solo trials use local wind and an empty cargo manifest. |
| Harbor arrival and departure | 160/160 reached a berth and sailed away at all 49 ports, including the revised Philadelphia approach. |
| Occupied berth | Two consecutive arrivals tied up at 77 s and 367 s. Zero simultaneous claims on that berth. |
| Following | A camera 32 m astern stayed with one hull all the way from Port Royal to Passage Fort, about 27 minutes. Two 98-second gaps with a return between them retained the model. A continuous 102-second gap released it. It continued to sail and returned on reapproach. |
| Headwind and calm | Eight tack changes in the headwind test. Maximum sampled difference between visible heading and direction of travel was 0.54 degrees. Speed fell below 0.001 m/s after 100 s of calm. |
| Shared fleet | In one 8.5-hour replay along Port Royal, Port Morant, Petit-Goâve and Jamestown, 10 distinct vessels were within 350 m offshore, 17 within 1,050 m. Daylight and night lamp states both observed. |
| Eight-hour salvage | 64 seeded replays, 593 opportunities, average 9.27, range 5–13. 37 of 64 trips had 8–10. 495 opportunities were over 3 km from a port. Counts measure spawns, not guaranteed sightings or recoveries. |
| Rewards and persistence | 200,000 draws included 20,012 silver casks, 171 with at least 90 silver, 10 with exactly 100. All integer amounts occurred. A saved cask retained its payout and schedule. Two open attempts paid once. |
| Hook and existing play | Hook retrieved a cask 14 m abeam at 2 m/s. The stowed reward survived reload. Chart checked against 49 destinations. Seven player hulls accepted mounted lanterns. |
| Flame and flukes | Lit flame changed intensity at a stationary mounting point. Daylight extinguished the NPC light. The sounding fluke rose about 2.27 m above the sampled surface, then submerged and generated a wash. Breach produced a larger impact. |

These tests sample particular weather, hulls and routes. They do not cover every close encounter between traffic and a player or between two moving ships. The pilot reserves berths, with no general ship-to-ship collision avoidance added in this release. Human visibility from a particular helm will depend on the sails, sea and weather. Windows startup, sustained frame rate on the RX 580 and a human eight-hour playtest still need checking. Godot reported resource cleanup warnings at process exit in the automated runs.

## Reproducing the checks

Build with the instructions in the repository README. Use a separate local save profile. Run each script below with a matching Linux Godot editor binary and the rebuilt PCK. The tests create disposable saves.

```sh
for test in merchant_arrivals merchant_voyages merchant_queue pilot_traffic shipping_traffic harbor_life passage_442 ship_lanterns
do
  XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --main-pack build/windows/PortRoyalAtlantic.pck --script "$PWD/qa/$test.gd"
done
```

The baked approaches live in game/data/merchant_berths.json and merchant_piers.json. To regenerate them, run qa/berth_survey.gd and qa/delaware_survey.gd against the 0.5.1 pack with SURVEY set to a common empty output directory. From the repository root run `python tools/merchant_berths.py "$SURVEY"` with NumPy and SciPy installed. Rebuild and rerun the voyage checks.
