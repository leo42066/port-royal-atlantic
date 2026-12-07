# Credits and licenses

Godot Engine 4.7.2 Stable powers the Windows executable. Its MIT license and the engine's compiled dependency notices are in **Godot-Licenses.txt**, extracted from this engine build.

The bright-star data comes from **HYG v4.1, David Nash / Astronexus**. The distributed catalogue subset and the derived star atlas are licensed under Creative Commons Attribution-ShareAlike 4.0 International. Changes include selecting stars through apparent magnitude 6.25, removing the Sun, retaining four columns, substituting a neutral colour index where absent, and baking an equatorial star atlas. Files covered by this attribution are `tools/bright-stars.csv` and `addons/atmosphere_forge/data/stars.png`. Preserve the attribution and license when redistributing those assets or adaptations.

Source and license

- https://github.com/astronexus/HYG-Database/tree/main/hyg/CURRENT
- https://creativecommons.org/licenses/by-sa/4.0/

Cloud density volumes, atmospheric columns, blue noise, procedural audio, station architecture, terrain, water and vegetation are generated for this project. Laboratory controls use Godot's bundled UI font. JPL Horizons reference observations in the QA comparison are credited to NASA/JPL Solar System Dynamics. The application operates offline.


## Voyage 1.2 additions

The reference helm reuses the project owner's starter sloop, rigging and ship materials from Port Royal Atlantic v0.4.31. The exported GLB and extracted material images are confined to the reference consumer. The sloop is excluded from the drop-in addon. The ship wood includes the CC0 Brown Planks 03 material from Poly Haven. The legacy comparison frames depict the owner's original game and its credited environment assets. No legacy HDR sky images are required by the new runtime.

- https://polyhaven.com/a/brown_planks_03
- https://polyhaven.com/license

The regional atlas uses monthly long-term means of eastward and northward 10 m wind and 2 m air temperature from NCEP/NCAR Reanalysis 1, 1991–2020 climatology, provided by NOAA PSL, Boulder, Colorado, USA. The atlas includes all twelve months. The project crops the coverage, converts K to °C, rounds samples and interpolates at runtime. This is a seasonally informed fictional weather simulation set in 1691. Original GDScript and shader changes cover the host adapter, storm field, integration fixtures, night-sky effects and weather review consumer.

- https://psl.noaa.gov/data/gridded/data.ncep.reanalysis.derived.surfaceflux.html
- https://psl.noaa.gov/thredds/catalog/Datasets/ncep.reanalysis.derived/surface_gauss/catalog.html
- https://ssd.jpl.nasa.gov/horizons/

All five audio auditions are synthesized by the addon. The review's real-time discharge uses the recorded event's own variation seed, physical travel delay and host attenuation.

## Lunar and Galactic survey imagery

The 4096 × 2048 lunar colour map is derived from the 2019 NASA Scientific Visualization Studio CGI Moon Kit by Ernie Wright. LROC Wide Angle Camera colour observations are credited to NASA/GSFC/Arizona State University. Laser altimetry is credited to the Lunar Orbiter Laser Altimeter team, NASA/Goddard/MIT. The bake filters the original elevation data into local surface slopes plus terrain height. The renderer computes illumination and phase from the Sun, Moon and observer. The body-fixed orientation follows the IAU coefficients reproduced in NAIF planetary constants kernel pck00011.

- NASA SVS CGI Moon Kit and individual dataset credits: https://svs.gsfc.nasa.gov/4720/
- NAIF planetary constants: https://naif.jpl.nasa.gov/pub/naif/generic_kernels/pck/pck00011.tpc

The diffuse Galactic background is derived from the 4K Milky Way layer of *Deep Star Maps 2020*, NASA’s Scientific Visualization Studio, Ernie Wright. The source incorporates ESA Gaia data processed by the Gaia Data Processing and Analysis Consortium (DPAC). The diffuse layer is tone-scaled, compressed and combined with independently drawn foreground stars. The previous HYG CC BY-SA 4.0 credit also covers the rearranged catalogue in `data/stellar_cells.bin`. The program and video operate offline.

- NASA SVS Deep Star Maps 2020 and full data credits: https://svs.gsfc.nasa.gov/4851/
- ESA Gaia: https://www.cosmos.esa.int/web/gaia


## World atlas 1.4.0

NCEP/NCAR Reanalysis 1 data provided by the NOAA Physical Sciences Laboratory, Boulder, Colorado, USA. Forge uses the 1991–2020 monthly climatologies of 10 m wind components and speed, 2 m temperatures and specific humidity, surface and sea-level pressure, total and convective precipitation, total cloud fraction, and the surface land mask. The project derives humidity, day/night amplitude, marine wind near coasts, polar caps and the binary grid. The western Atlantic values retain the published regional rounding. The full URL and SHA-256 of each input are in data/global_sources.json. The rebuild script is tools/bake_global.py in the editable project.

https://psl.noaa.gov/data/gridded/data.ncep.reanalysis.html

## Seasonal weather, 1916–2015

Cyclone tracks are derived from the NOAA National Centers for Environmental Information International Best Track Archive for Climate Stewardship, version 4r01. Credit Knapp et al. (2010) and Gahtan et al. (2024), dataset DOI 10.25921/82ty-9e16. Source wind agencies retain different averaging periods. See the data manifest and SEASONS.md for selection, gap handling and analogue intensities. https://www.ncei.noaa.gov/products/international-best-track-archive

Surface wind and precipitation are derived from NOAA-CIRES-DOE Twentieth Century Reanalysis Version 3, provided by NOAA PSL, Boulder, Colorado. Support for the 20CR project comes from the U.S. Department of Energy, Office of Science Biological and Environmental Research, and NOAA Climate Program Office. Reference Slivinski et al. (2019), DOI 10.1002/qj.3598. https://psl.noaa.gov/data/20thC_Rean/

The rainfall-seasonality mask adapts the global monsoon criteria described by Wang and Ding (2008), with a separate wind-reversal criterion for Asian waters. https://cp.copernicus.org/articles/10/2007/2014/
