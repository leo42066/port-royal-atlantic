# Port Royal Atlantic 0.6.4 Playtest 7

Choose **Continue** for your current voyage or **Load Game** to select a career and snapshot. The migration retains money, outstanding freight, equipment and previously purchased supplies. A heavy existing bag slows walking. Put provisions into a chest to reduce your carried weight. The removed 300-silver refit stays off sale and balances carry forward.

## Changes you can play

- The clock now shows local air temperature. Freedom Units display °F, pounds and ounces. Metric displays °C, kilograms and grams.
- In cold, wet or spray-laden conditions, ice grows on the deck, rails and exposed mast fittings. It changes displacement, trim and stability. Buy the ice mallet at a cold-region provision counter, step away from the helm, equip it in inventory and strike nearby ice with the left mouse button. Right click puts it away. A wool sea coat reduces exposure.
- The provision shop shows item weights. Bags and physically placed chests have independent weight limits. Move fish, clothing, provisions and loose equipment between containers. Cargo remains separately labeled by contract and destination.
- Freshwater, coastal and offshore populations vary by region. Catches keep their origin. Raw, grilled and salted fish age during play. Use the salting barrel from the provision counter, load it aboard, bring salt, aim at the barrel and press F. Choose the quantity and species to cure or retrieve. Each fish uses one measure of salt and one barrel use.
- At a shipbuilder, open **Worldwide catalog** to see the rotating model, dimensions, capacity and selling yards. Select a source yard to preview delivery to your current port. An order costs the hull price and freight up front. You can sail during delivery. Collect at the receiving yard and receive credit for your current hull after unloading.
- J opens the manifest, logbook, achievements and paid local grounding recovery. A recovery quote gives the distance and fee before it moves the hull. Voyage history starts from passages made in this version. Earlier discovery records still count.
- NPCs use the player’s sail response and load-dependent acceleration. Mooring lines handle the final approach. Town walkers can travel between scheduled activities, and the nearest merchant ships share a pool of crew for the helm, bow and sheets.
- On the chart, three surveyed turns correct 16 routes that crossed shallow water. The map skips covered raster draws and reuses label widths. Bow and stern lamp glows now work with either projection sign and diminish with local visibility.

All tuning values in **Review/Playtest7/provisional-balance.json** are for owner review. The source of those values is **game/career/trial_balance.json**. The copy in the ZIP is a reference. The salting barrel currently uses the existing cask mesh. The coat uses inventory art and the mallet uses a functional in-game model.

## Assignment checklist

| Section | Status | Evidence and limits |
|---|---|---|
| 1. Ownership | Implemented and tested | Main game consumes the installed Forge interface. Towns and crews use existing rigs. |
| 2. Workflow | Implemented and tested | Source, automated release checks, captures and measurements accompany this build. |
| 3. Geography | Implemented and tested | 1,544 routes from eight departures, 194 ports from the earlier underway fixture, independent basin checks, nine strait passages, six Pacific islands and sampled terrain. This survey cannot certify every stretch of coastline. |
| 4. NPC oil lamps | Implemented and tested | All seven hulls measured in Compatibility and Forward+ on software rendering, including bow-on, broadside and stern-on. Clear-night glow at 2.1 km. In-engine output also checked a St. Augustine rainstorm (15.9 mm/h), Bering fog and Boston daylight using observations from the installed Forge package. Physical Windows GPU visual review remains open. |
| 5. Cargo | Implemented and tested | 56 identical 85 lb canvas packages across two contracts. Saved, reloaded, rejected at the opposite warehouse and paid 588 silver on correct delivery. Disposable career. |
| 6. Business signs | Implemented — awaiting owner visual review | 776 local names. One named frontage per service. Captures and sampled placed signs supplement the data audit. |
| 7. Port interiors | Implemented — awaiting owner visual review | Animated clerk book height checked at three sites. Roof seats follow measured surfaces. Service routes and door collisions are exercised in the regional room suite. Individual bird contact poses and every furnishing still need visual review. |
| 8. Salvage hook | Implemented — awaiting owner visual review | Equipped first-person capture. Continuous swept hemp geometry. |
| 9. Shore wash | Implemented — awaiting owner visual review | Same shoreline from the sloop helm by day and at night. Dark surf can be hard to distinguish. Local audio gain follows depth and swash. Listening on owner hardware remains open. |
| 10. Sailing physics | Implemented and tested | 525 combinations across seven hulls, five load arrangements, three winds and five angles. CSV reports calculated rudder radius, 10 s and 90 s speeds, draft and list. The radius is a steady-state calculation. |
| 11. Departures | Implemented and tested | Multi-origin route checks, existing under-way and cast-off tests. Cast-off momentum, swept contact and wind are retained. |
| 12. Player and NPC parity | Implemented and tested | 84 matched cases, maximum speed-step difference below 0.000001 m/s. Following the same merchant from Port Royal to Passage Fort took 1,722 simulated seconds. Three incoming merchants berthed in one simulated hour at Port Royal. |
| 13. Personal inventory | Implemented and tested | Carry mass, overload walking effect, purchases and migration preserve possessions. |
| 14. Storage | Implemented and tested | Two physical chests, rejected overcapacity transfer, conservation of carried plus stored mass and restored contents. |
| 15. Units | Implemented and tested | Both unit selections persist. Verified temperature changes with the clock display and inventory mass stays fixed. Freight, bag, chest, market and payload use the shared formatter. Internal mass remains independent of units. |
| 16. Regional fishing | Implemented — awaiting Atmosphere Forge integration | Regional/depth/season selection works. Where available, the fish table can consume water temperature. The installed weather interface supplies air temperature. |
| 17. Fish trading | Implemented and tested | Same preserved Atlantic tuna priced at Boston and Nagasaki with origin retained. |
| 18. Spoilage | Implemented and tested | Simulation clock and remaining freshness preserved at salting, transfer and reload. |
| 19. Salting barrel | Implemented and tested | Store transaction, physical item, quantity chooser, salt consumption, remaining uses, retrieval and storage. |
| 20. Ship catalog | Implemented and tested | Seven previews and selling locations. The legacy escort is listed as service-only. |
| 21. Imports | Implemented and tested | Nagasaki to Boston, delayed collection, wrong-port rejection, arrival away from the yard, trade-in on collection. |
| 22. Recovery | Implemented and tested | Local search in 1 m rings, hull clearance, single charge, cargo preservation and open-water rejection. |
| 23. Captain’s log | Implemented and tested | Departure, arrival, dates, distance, freight IDs, delivered units and earnings stored per voyage. |
| 24. Achievements | Implemented and tested | Persisted milestone IDs and single-award checks. Provisional thresholds. Default silver rewards are zero. |
| 25. Weather ownership | Implemented and tested | Existing temperature/precipitation/wind interface supplies the host. Controlled tests exercise consequences. |
| 26. Temperature HUD | Implemented and tested | Local Forge temperature shown beside the clock. |
| 27. Winter clothing | Implemented — awaiting external asset integration | Coat purchase, mass, equipment state, stowage and exposure response. Final wearable art belongs to Blender. |
| 28. Ship icing | Implemented — awaiting Atmosphere Forge integration | Controlled deposition, windward asymmetry, added mass, draft, local removal, melting and actual save/load. Final Bering weather package integration awaits handoff. |
| 29. Ice mallet | Implemented — awaiting owner visual review | Equipped first-person strike, local fragments, impact sound and reduced ice mass. |
| 30. Town residents | Implemented — awaiting external asset integration | Local civil-time schedule, walkable routes, work, shopping, social stops and return to starting residence station. Existing poses provide functional activity; specialist animations await Blender. |
| 31. Merchant crews | Implemented — awaiting external asset integration | Near-distance pool, helm, lookout and sail stations using existing rigs. Specialized animations and final art await Blender. |
| 32. Careers and autosaves | Implemented and tested | Multiple-career, rotating snapshot, manual slot and Continue checks. The release workflow gates publication on a real 30-minute native Windows autosave, protected manual slot and successful reload. Its output is a separate release asset. |
| 33. Map performance | Implemented — awaiting owner visual review | On Linux llvmpipe OpenGL at 1280×720, 80-sample same-host zoom p95 measured 28.495 ms before and 27.764 ms after. Earlier 19.90 ms target remains open. Hardware frame pacing awaits owner testing. |
| 34. Resource leaks | Implemented and tested | Removed two orphan chest labels and a whale-spout allocation in standalone port scenes. Four career/map/save/load cycles returned zero orphan nodes at each sample. Static allocator readings varied from 1.45 to 1.54 GB. Some renderer shutdown diagnostics remain. These runs do not establish multi-hour memory stability. |
| 35. Checklist | Implemented and tested | All numbered sections appear in this table. |
| 36. Windows delivery | Implemented and tested | Publication requires Windows executable startup, checksum, a real elapsed-time save and the public full ZIP check. |
| 37. Existing quality | Implemented — awaiting owner visual review | Existing lighting, ocean, wildlife, salvage frequency, music, cargo placement, scale, cooking and career compatibility retained. Target machine is the owner’s i7-4790K/RX 580/16 GB desktop. |

**Explicitly excluded by owner** — expanded cooking, death, reputation, insurance, final economy rebalance, oversized freight, multiplayer, VR, new weather simulation and major character or building art.

## Verification files

**WORLD-TESTS.txt** records the packaged build checks. **WINDOWS-AUTOSAVE.txt** is produced by the native release run. **Review/Playtest7** contains in-engine captures and the local physics measurements. Frame times and renderer results were measured on Linux software rendering. No physical RX 580 or owner save was used. The owner’s 56-package voyage was represented with a disposable equivalent.
