**Historical assignment for 0.5.0.** Forge 1.4.0 has since been integrated. Use the [0.5.1 guide](../../windows/Review/World-Weather-0.5.1.md) for current builds. The files and instructions below refer to the earlier branch.

# Worldwide Atmosphere Forge update for Port Royal Atlantic

Start with the editable Atmosphere Forge 1.3.0 addon pinned by this game. Build the next Forge release in its own project. This folder supplies candidate worldwide climate data and tests. The 0.5.0 game uses a regional adaptation of 1.3.0. The standalone addon has yet to adopt it.

## The contract between Forge and the ship

Forge owns the wind at a physical position, date, elapsed time, seed and height. Supply consistent sustained flow, gusts, direction, temperature and storm outflow to the helm, flags, spray, waves, clouds and NPC captains. The game owns chart projection, apparent wind, sail drive, tacking, leeway, grounding and the Panama tow. Keep the existing 1:50 world and local Jamaica survey. A change of helm position, camera direction, zoom or weather menu must never create wind.

Inspect game/weather/hosted_voyage.gd and the two files in tools/forge_overrides under voyage/world.gd and data/atlantic_normals.json. The original wind lookup clamps to its lowest latitude near 8.6° N. The Americas adaptation extends the monthly grid, preserves overlapping legacy cells, uses absolute latitude for broad pressure belts, evolves weak-gradient pockets in time and gives gust noise a steady translation. In the old advection expression, multiplying instantaneous flow by total career age magnified small flow changes during long careers. Reproduce the day-20 and day-180 tests before changing this.

## Worldwide input delivered here

Decompress global-normals.json.gz. It contains 12 monthly grids for eastward and northward 10 m wind components in m/s and 2 m air temperature in Celsius. Coordinates ascend with latitude and longitude. The final longitude repeats the first data column at the other side of the date line. tools/forge_global_normals.py generated it from NOAA PSL NCEP/NCAR Reanalysis 1 monthly means for 1991–2020. Every value was checked for finiteness and every seam column for equality. This file is separate from the game pack. A monthly average alone cannot represent wind variability or prove local conditions.

Use an efficient binary import, interpolate vector components between grid cells and adjacent months, wrap longitude, and explicitly handle polar limits. Convert northward velocity to the game's south-positive Z exactly once. Make the pressure, gust and storm coordinates continuous across the date line as well. Verify latitude and wind direction in both hemispheres, trade winds, midlatitude westerlies, convergence zones and monsoon reversals against the source data. Use regional terrain shelter only where exposure justifies it. Leave room for genuine calms and headwinds. Preserve existing rain probability, sky appearance, cloud shadows, time progression, save history and deterministic simulation. Avoid per-frame parsing, wind floors and route-specific boosts.

## Release gates

1. Compare the present game and candidate in disposable profiles using qa/americas_wind.gd, qa/americas_air.gd, qa/outbound_tacks.gd, qa/voyage_weather.gd and qa/americas_passage.gd. The review record describes seeds, course, measurements and limitations. Run against the actual candidate pack after dropping just the two regional wind overrides. Preserve unrelated Forge overrides.
2. Test opposite sides of the date line, equator crossings, both seasonal transitions and December to January at fixed points and aboard moving ships. At each point log coordinates, date, seed, wind vector, speed, wind-from bearing and actual ship speed. Distinguish a headwind from a calm. Compare repeated seeds, long careers and save/reload. Report every sustained near-calm and one-second discontinuity, including worst cases.
3. Check both Panama approaches, the lake, Passage Fort centerline and both banks, the slow Petit-Goâve–Jamestown sloop, the Brazil coast and southern Chile. Add Pacific, North Atlantic, Indian Ocean and Asian routes to the standalone world tests. Preserve the existing lock timing and keeper power at zero wind.
4. Deliver the editable addon, pinned ZIP and hash, Windows example, raw test logs and a game integration diff. Profile on the RX 580 with the same camera and settings, excluding screenshot capture. Retain the working regional build until the replacement passes game-level testing.

Data source [NOAA PSL](https://psl.noaa.gov/data/gridded/data.ncep.reanalysis.html). Download the uwnd.10m, vwnd.10m and air.2m files with suffix .mon.ltm.1991-2020.nc from the [surface archive](https://downloads.psl.noaa.gov/Datasets/ncep.reanalysis.derived/surface_gauss/). Name the local inputs uwnd.10m.nc, vwnd.10m.nc and air.2m.nc.
