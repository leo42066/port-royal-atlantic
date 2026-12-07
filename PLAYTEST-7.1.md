# Port Royal Atlantic 0.6.4 Playtest 7 Revision 1

Extract the full Windows ZIP and start PortRoyalAtlantic.exe. Choose Continue to resume a career, or use Load Game to select a snapshot. The 37-section corrective checklist and gameplay instructions are in PLAYTEST-7.md.

## Chart

A waypoint placed across the Pacific map seam now stays visible and editable from either side. The chart accepts older saved coordinates, including marks more than one world-width away. Port markers retain their sizes, discovery colors and dark outlines. The chart now draws the markers from a shared high-resolution texture and checks label collisions only in the relevant screen rows.

The 1280 × 720 Linux OpenGL Compatibility benchmark on Mesa llvmpipe used 80 measured zoom frames per run. Playtest 7 measured 11.597 ms median, 25.459 ms at p95 and 26.431 ms maximum. The revision measured 11.310 ms median, 16.233 ms at p95 and 41.297 ms maximum. The Review/Chart folder contains before-and-after views of the world chart at the same zoom. A sustained 60 FPS on the owner's Windows RX 580 still needs a hardware playtest.

## Loose gear and existing saves

Taking a candle or lantern out of the bag now preserves its physical weight. A ship exchange keeps a loose lantern left ashore at its original location. When loading an older career, the game recognizes a loose lantern that the old exchange also tagged as bagged. It retains the package, location and remaining wax. Existing loose candles and lanterns adopt the same configured weight used in the bag. Freight contracts, balances and the save format carry forward.

## Verification

The waypoint and loose-gear regressions are exercised against the actual game pack in the release workflow. WORLD-TESTS.txt includes their results. The Windows job launches the packaged executable, verifies a real-time autosave and compares the public download with SHA256SUMS.txt. The owner's St. Augustine save, longer interactive voyages, final visual judgments and physical RX 580 frame times require the owner's playtest.

This revision uses the weather version already present on the Playtest 7 release branch. The separate Forge 1.8.0 integration has its own test results. Expanded cooking remains on hold.
