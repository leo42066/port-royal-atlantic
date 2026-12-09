# Port Royal Atlantic · 0.6.4 Playtest 9.3

Extract the full Windows x64 ZIP to a new folder. Launch PortRoyalAtlantic.exe and choose **Continue** for an existing career. Keep the previous folder until you've checked the new version.

## The ship’s journal

**Esc** opens the pause menu with live voyage details, supplies and shortcuts to the existing pages. **J** still opens the cargo manifest. The Fishing Guide stays in the pause menu. The shared navy and brass theme covers the title, menus, inventory, physical chests, desks, settings, journal and in-game panels. The item view uses your own stacks and the existing artwork. Clearing the Controls search restores the complete binding list.

Freight details show actual weight aboard, agreed and paid silver and any existing urgent terms. New orders still require a visit to the shipping office. The interface update leaves the rules for freight, fishing, cooking and trade unchanged.

## On deck

The instruments use brass-edged panels, a numbered nine-slot hotbar and color-coded survival gauges. The fishing display reads the existing line tension and retrieval values. The on-screen prompt follows your assigned pull button. Compact survival bars, percentages and the FPS option remain available in Settings.

## Reading the chart

**M** opens the chart. Choose **Local**, **Regional** or **World**. Drag to pan, scroll over a point to zoom, or use **Center ship**. Shift-click to add a waypoint, drag it to move it or right-click it to remove it. The gold line shows the plotted course. Check the water ahead before following it.

Local soundings are in metres. The contours follow 2, 5, 10 and 20 metres of depth. Pale stripes indicate less than 2 metres. Amber stripes mark water at or below the current 0.60 metre grounding threshold. Ochre outlines show quays and piers, with the full set of live berth obstacles close to port. Crosses mark modeled shoreline rocks in the loaded scenery. Anchors identify shipyards. The regional and world views simplify the detail for passage planning.

Reef and sandbank shallows appear by depth wherever the game models them. The terrain has no separate coral or sand classification. Deep channels are visible between the contours. The chart makes no claim that a route is clear of hazards. The hull can also make contact with the dock. Load sinkage measures the cargo and equipment contribution to immersion. The game doesn't use full loaded draft for grounding, so the chart gives no under-keel clearance estimate.

## Verification

See **ACCEPTANCE-9.3.txt** for checks run on Windows and **Review/Playtest9.3** for paired images and resolution checks. The chart tests approach the beach off Port Royal and Port Morant light and loaded, compare collision with the chart, and check waypoint persistence. The rendering checks use Godot on software OpenGL. They cannot establish a frame rate on an RX 580.

Existing careers use the same save format. This release keeps the original world, fleet, handling, weather, soundtrack and credits. See MUSIC_CREDITS.txt for Scott Buckley’s attribution.
