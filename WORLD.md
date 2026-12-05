# Port Royal Atlantic 0.6.1 world playtest

Choose a starting port from the first voyage menu, or continue your existing career. Open the chart with M and choose Full chart. Zoom toward a coast to see smaller ports. Click a port or use the destination list. The pilot plots a course from your current ship and the displayed distance is in playable nautical miles. Freight offices can send you anywhere. Regional work is weighted more heavily, and individual boards remain random.

## The world

The original 49 call IDs stay in place. A further 136 ports extend the trading world through the North Atlantic, Mediterranean, Black Sea, Africa, Indian Ocean, East Asia, Oceania, the Pacific islands and the western coast of North America. See PORTS.csv in the Windows folder. The chart joins across the Pacific. The Arctic is bounded at its northern edge. Narrow passages, approaches and individual port positions have been adapted to the game's compressed scale. The Suez passage is sailable and Panama retains its existing lock sequence. Game time and vessel handling have no new acceleration. This is a fictional trading sandbox with modern place names and flags where useful.

The new waterfront uses 48 service buildings from 12 sets. Look for the warehouse, shipping office, provisions and shipyard. Their authored entrances and desks are connected to trading and freight. The Singapore office and the Guangzhou office may share a building. Neighborhoods inherit town plans and residential architecture from the original game. Coast colors and vegetation density vary with land cover and use the existing Arbor plant library. The old detailed survey and the authored Jamaica channel remain. Away from the original survey, open coast relief is sampled every 96 game meters and harbor approaches every 12 meters. Sea ice hazards are sparse fixed icebergs in a western North Atlantic belt.

The merchant fleet serves 207 additional trade lanes. A merchant near the player uses the same wind field and sail response, with the existing berth and visibility rules. Ships carry an ensign and a nameboard at the stern. Thirteen named yards have regional selections from the seven existing hull patterns. Smaller ports offer common coastal stock. Inspect stock at the yard. There are no new modern hulls or multiplayer systems in this release.

## Saves and installation

Extract the entire ZIP into its own folder. Run PortRoyalAtlantic.exe alongside PortRoyalAtlantic.pck. No old installation or updater is needed. Continue can read the older Americas career. A new save writes world-v1.cfg and rotates its backup in the game's normal Godot user data folder. The older americas-v1.cfg is left in place. Earlier builds cannot open the expanded career. Back up your saves before an extended trip.

## Rebuild from the repository

Check out the release tag or voyage/world-ports. On Ubuntu use Godot 4.7.2 stable on PATH, Bash, Python 3.11 or newer, NumPy, SciPy, Pillow, curl and unzip. Run `bash tools/world_build.sh` from the repository root. The first build downloads the checked NOAA relief archive, the pinned building kit, the Forge addon, the original recordings from the prior Windows release and the additional surface and ensign sources. It imports the building scenes and generates game/globe before building the full executable and pack. To rebake after changing the roster or terrain generator, remove the generated game/globe directory in your local checkout first. The Actions workflow uses content keys for the chart cache. Editable Blender scenes, validation files and licenses are in the [waterfront source kit](https://github.com/leo42066/port-royal-atlantic/releases/tag/waterfront-source).

## Verification scope

The bake checks all terminal pairs for graph connectivity. The tests open the actual PCK in Godot. They check lane centerlines against terrain, eight replans, merchant berth maneuvers, ice contacts, a world career save and reload, winds at three times in 136 new harbors, a seam sample, and collision clearance on the designed walks to 740 counters. The run also captures player views and starts the Windows executable on a native Windows runner. The migration test runs qa/world_previous.gd in the previous released pack to create a fresh synthetic career on the runner and removes the temporary profile after testing. Details are in WORLD-TESTS.txt. Testing an arrival maneuver starts at the mooring approach. A walk check samples the player's clearance along a path. Neither simulates an entire passage. The RX 580, full real-time circumnavigation, old personal saves, all interior props, all wind conditions and cargo operations in each port still need human review.

## Data credits

NOAA National Geophysical Data Center, ETOPO1 1 Arc-Minute Global Relief Model, Ice Surface, 2009, DOI 10.7289/V5C8276M. Resampled for game terrain and harbor grading. Blue Marble Next Generation imagery by NASA Earth Observatory via basemap-data 2.0.0 supplies approximate surface color classes. Ensign artwork is from flag-icons 7.2.3 by Panayiotis Lipiridis and contributors under the MIT license. See Licenses for the complete notices and building kit credits. Music credits remain in MUSIC_CREDITS.txt.
