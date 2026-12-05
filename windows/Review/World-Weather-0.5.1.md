# World weather on the Americas chart
**Port Royal Atlantic 0.5.1 · December 5, 2026**

![Helm on the Atlantic approach to Panama](World-Helm-0.5.1.jpg)

This view is from the shipping game pack on the Colón approach, looking toward the starboard side. The capture uses Godot 4.7.2 Forward+ on software Vulkan at 960 × 540.

## Take your existing ship out

Extract the full Windows ZIP into its own folder. Run `PortRoyalAtlantic.exe` and select **Continue**. Keep the executable and its adjacent PCK together. The full game contains Forge and the music. The separate Forge download on GitHub is for building from source.

Progress continues in `user://americas-v1.cfg`. On the first Continue from a 0.5.0 career, the game copies the selected Americas save to `user://americas-before-forge-1.4.cfg` if that backup does not already exist. The backup captures the moment of migration and stays untouched by autosave. Starting a New Career replaces the working Americas save. To restore the migration snapshot, close the game, make a copy of the entire profile folder and copy the snapshot over `americas-v1.cfg`. The older Atlantic career stays separate.

The original voyage clock and seed continue. Wind, cloud drift and local storm conditions may differ on first load as the new model evaluates the same location and date. The rain setting remains under **Settings → Gameplay**. It governs whether new systems produce precipitation. Existing storms can finish. There is no time acceleration in the game.

## What changed

The 0.5.0 regional grid ended beyond the Americas. The new atlas interpolates twelve months of NCEP/NCAR climatology for both hemispheres, including marine winds near coasts. Forge combines those monthly patterns with moving weather systems and gusts. Weather runs offline. The chart still has 49 playable ports and retains the Jamaica harbour scale. The current game already supplied the expansion coordinates to the weather interface. We verified the geography of every port. Sail physics, NPC pilots and the water continue to receive wind through the existing game interface. We adjusted the fair-weather HUD wording at southern temperate latitudes. No changes to canal timing, buildings, fishing, cargo physics or the sailing controls.

The supplied complete addon includes the cloud transition and long-voyage gust fixes. The build now fetches that exact archive by checksum and packs it directly. The regional overrides and their old generator were retired. Credits accompany the game in `Licenses/Atmosphere-Forge`. The atlas is a climatic baseline for a fictional voyage. It cannot resolve shelter at individual trees, piers or lock gates.

## What the helm tests found

- **Passage Fort outbound.** Both channel legs, two wind times, port and starboard turns. All 16 tacks completed. The lowest speed during any tack was 3.44 kn. Sailing parallel to the channel center maintained way. The near-bank fixture can still ground in both builds.
- **Petit-Goâve to Jamestown.** In seed 6, a fixed station three quarters along the direct line saw 17 consecutive minutes at or below 2 kn in 510 one-minute readings in both builds. A sloop starting at that station covered 1,486 m of chart displacement in 30 simulated minutes under the actual sail solver in both builds. The simulated sunset reached darkness after two hours.
- **Panama.** Six complete simulated passages in the actual game physics loop. Three keeper handoffs in each direction for seeds 1691, 17 and 9821. No stalls logged in the sailing legs. Separate checks covered mid-lift reloads, opposing traffic, gate clearance and keeper release. The coastal test at 5.6472° N, 77.5323° W with seed 9821 and elapsed 1,729,579.59 s returned 5.94 kn.
- **Rain and sky.** At Colón, 336 half-hourly observations over one simulated week with seed 1691 gave 0 wet readings at the 0% slider and 38 at 100%, starting each test with a fresh field. The cloud test replayed five earlier helm records and checked transition weights at 30, 60 and 120 Hz. These checks cover simulated states and one rendered view. A continuous visual watch through a live storm is still useful.
- **Global coordinates.** Maximum discrepancy across 49 port anchors was 0.00000382°. Paired wind readings on the two sides of the date line differed by at most 0.010 kn at five latitudes and two dates. The Arabian Sea mean wind reversed between January and July. These global checks sample the weather API outside the playable chart.
- **Continue.** A separate 0.5.0 process wrote an offshore voyage with a signed freight order and packages staged for pickup. A fresh 0.5.1 process retained the hull, silver, order, packages, position, speed, heading, destination, clock, weather state, thunder listener and 65% slider. The backup matched the original file hash. A second save and reload repeated the wind at the saved instant.

## Where light air remains

In a survey of 1,776 matched route points across three seeds and four dates, readings below 2 kn fell from 8 to 5. The longest run of subsequent weak one-minute readings at those particular sites fell from 7 to 4. The largest change in wind vector during a one-second, three-metre displacement increased from 0.464 to 0.520 kn.

The denser survey below sampled 5,454 positions and times per build on 13 routes, spacing observations by up to 350 chart metres at a nominal 2.8 m/s. Each route uses three seeds and starts on career day 0 or 180. At each weak sample, the test holds position and samples once per minute until wind reaches 2 kn or the three-hour cutoff. The last column shows the longest run of subsequent weak readings. These are sampled locations, with no guarantee on calm duration elsewhere.

**Watch the Pacific off Nicaragua.** On the Puntarenas–Acajutla route the longest measured run grew from 8 to 28 minutes. The new case is near 10.709° N, 86.525° W, seed 9821, elapsed 15,553,847.46 s. Genuine calms remain possible. No minimum wind was added. If you get becalmed, F12 at the start and end will help replay the exact weather.

| Route | Samples | Median kn, 0.5.0 → 0.5.1 | New min–max kn | New readings below 2 kn | Longest weak spell in min, 0.5.0 → 0.5.1 |
|---|---:|---:|---:|---:|---:|
| Port Royal to Colón | 324 | 13.98 → 14.07 | 4.41–22.32 | 0 | 0 → 0 |
| Colón to Cartagena | 162 | 8.04 → 8.42 | 0.41–17.35 | 1 | 0 → 7 |
| Belize Town to Livingston | 102 | 9.47 → 9.47 | 6.07–12.43 | 0 | 0 → 0 |
| Bluefields to Limón | 84 | 9.54 → 9.66 | 3.47–14.97 | 0 | 0 → 0 |
| Puntarenas to Acajutla | 294 | 8.13 → 8.17 | 1.30–15.32 | 4 | 8 → 28 |
| Panama City to Guayaquil | 582 | 8.08 → 7.09 | 1.96–15.12 | 1 | 8 → 1 |
| Guayaquil to Callao | 582 | 6.76 → 6.03 | 1.46–11.15 | 1 | 0 → 5 |
| Arica to Valparaíso | 606 | 9.07 → 7.91 | 0.01–13.56 | 7 | 9 → 6 |
| Puerto Montt to Punta Arenas | 846 | 17.44 → 15.33 | 6.89–24.01 | 0 | 0 → 0 |
| Salvador to Rio de Janeiro | 588 | 8.31 → 9.59 | 2.77–17.88 | 0 | 0 → 0 |
| Montevideo to Buenos Aires | 108 | 10.48 → 8.59 | 3.76–13.05 | 0 | 0 → 0 |
| Punta Arenas to Ushuaia | 366 | 17.73 → 16.74 | 10.09–24.88 | 0 | 0 → 0 |
| Petit-Goave to Jamestown | 810 | 11.72 → 11.70 | 0.01–19.95 | 17 | 13 → 13 |

## Performance and verification limits

Linux headless Godot 4.7.2 timed the CPU call to `update_weather` during motion at 60 simulation steps per second. After 600 warm-up steps, each station recorded 3,600 timings. Values are microseconds, in order of median / 95th / 99th percentile. Individual runs vary with host load. This covers one CPU function and excludes rendering, traffic and captures.

| Station | 0.5.0 | 0.5.1 |
|---|---:|---:|
| Passage Fort | 81/297/667 | 86/142/236 |
| Colón | 75/298/646 | 86/187/333 |
| Rio de Janeiro | 74/341/674 | 120/207/375 |

The test runtime loaded the Windows PCK in Linux Godot. We have yet to verify native Windows launch, audible thunder, RX 580 frame times and long-session stability. Some harness processes reported leaked rendering or font resources during shutdown in both builds. There were no script errors in the release tests. For your hardware test, sail the Passage Fort centerline outbound, take either Panama crossing and watch one squall form and clear. Use F3 for frame rate, and leave F12 captures out of timing observations.

## Reproduce the results

From the v0.5.1 checkout use `python tools/build.py` with the Godot 4.7.2 stable editor. The pinned addon downloads from this GitHub release. To build with an existing copy use `--forge-from PATH`. For testing, extract the baseline 0.5.0 pack and the candidate pack. On Linux the runner below creates disposable profiles, including a shared profile for the two migration processes. It writes individual logs and checks exit codes and runtime errors. The capture script `qa/forge_helm.gd` needs a display and a writable directory in `CAPTURE`.

```sh
python tools/test_world_weather.py /path/to/0.5.0/PortRoyalAtlantic.pck /path/to/0.5.1/PortRoyalAtlantic.pck ./weather-logs
```

- Baseline PCK SHA-256 `4aad70769ef0931eef2afd237d63449e397e9077b40f078dd02d035114c481d0`
- Shipped PCK SHA-256 `d6a365d531025df79fbdb53437cdbb3f452f6be8b37b97dd7d4d6f876b5053ab`
- Forge archive SHA-256 `377ca96142e4480cea5f96694c207c2b8f06dea9447001068787ae7c5a32be01`
