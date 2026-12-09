# Port Royal Atlantic · 0.6.4 Playtest 9.4

Extract the complete Windows x64 ZIP into a fresh folder. Launch **PortRoyalAtlantic.exe** and choose **Continue** to load your existing career. Keep your previous game folder until you have checked the update.

## On deck and in port

- **Esc** opens the pause menu. The voyage summary follows the active career. The Fishing Guide, regional reputation and career statistics remain accessible from pause.
- The Career Statistics dashboard shows earnings by completed voyage, delivered package counts by type and your current regional tier. Use the seven categories for detailed records or **View All Achievements** for the full list.
- **J** opens the cargo manifest. Select a shipment to inspect its contents, payout and route. At the freight office, review an offer before signing. Destination photos are taken at the corresponding in-game waterfront. The cargo pictures represent crates and barrels. Existing urgent terms and payment rules are unchanged.
- Inventory search and categories dim other items in place so stack locations stay predictable. The item view follows the selected stack. Use the quantity controls before choosing a destination slot. For mixed-origin stacks, the quote shown applies to the first fish. A physical chest still opens alongside your personal slots and hotbar.
- Select stock to inspect supplies at a merchant. The shipyard shows the actual rig and hull with a rotation control. Catalogue speeds use full sail, optimal trim, an empty hold and a 12.2-knot wind. The turn rate uses full rudder at 2.9 m/s of way. Local stock, delivery quotes, trade credit and service restrictions still come from the game.
- Use the arrows in the Fishing Guide to move between species. The landed count stays in view while you scroll.
- The nine-slot hotbar uses the new provision and equipment artwork. The existing fishing display still reads line tension, retrieval and the assigned pull control.

## Charts

Press **M** to open the chart. Choose **Local**, **Regional** or **World**. Drag to pan, scroll to zoom and use **Center ship** to return to your position. Shift-click to place a waypoint, drag it to move or right-click to remove it.

Local depths are in metres. Contours show 2, 5, 10 and 20 metres. Boxed metre labels mark verified contour crossings. Decimal soundings show the water depth at the number’s position. Pale stripes mark water below 2 metres. Amber stripes show the existing grounding threshold of 0.60 metres or less. Ochre outlines mark piers. Crosses mark modeled shoreline rocks in loaded scenery. The harbor map draws streets, buildings and working quays from the port layout. The wider charts use shaded terrain and simplify the coast at distance.

Read the local depths before following a plotted course. Shallows and channels follow the terrain. There is no separate coral or sand classification in the world data. Load sinkage is only the contribution from cargo and equipment. Full draft and under-keel clearance are unavailable.

## Existing careers and verification

This is an interface and navigation chart update. It keeps the existing save format, geography, handling, Atmosphere Forge 1.8.0, credits, economy and 43-species fishing system. Fishing 2.0 and changes to delivery deadlines are outside this release.

**ACCEPTANCE-9.4.txt** records the Windows checks. **Review/Playtest9.4** contains paired game captures, resolution checks and the tested pack checksum. The graphical checks use software OpenGL. The owner's GPU and Forward+ lighting need a separate playtest.

An additional local cargo test reproduced the same blocked stair landing with both the 9.3 and 9.4 interfaces. With the first crate moved aside, both fixed-step runs cleared the stairs but the second crate slipped off the stack. The stacking and subsequent unloading assertions remain unresolved. One separate real-time run completed the sequence. No cargo physics were changed.
