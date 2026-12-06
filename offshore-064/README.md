# 0.6.4 offshore playtest candidate

The RX 580 acceptance test remains open. Extract the full ZIP into a fresh folder. Launch PortRoyalAtlantic.exe normally, or use Log-Voyage.cmd in a writable folder to record frame times during ordinary play. Both use your normal career. Back up your save before a long test. The diagnostic writes a local CSV beside the executable in 600-frame windows and excludes unfocused windows, menus and two seconds after F12. No data is uploaded.

## Replaying the offshore problem

The fixed-step test in qa/offshore_pacing.gd starts a ketch at chart position (-4213, -31040), heading 258.22°, full sail, 14% sheet, near the recorded location. It restores the weather seed and clock, turns the camera, moves the player at two rates, and triggers a whale each simulated minute. Run it against either pack with the Godot 4.7.2 editor binary and an isolated user data directory. The script uses 108,000 simulation steps, 30 simulated minutes, excludes the first 61 samples and disables autosave. There are no screenshots. This measures CPU work at sea in the playable scene. It does not measure displayed FPS in headless mode.

| Measurement in milliseconds | 0.6.3 | 0.6.4 candidate |
| --- | ---: | ---: |
| Physics script p95 | 1.076 | 0.708 |
| Physics script p99 | 1.747 | 0.974 |
| Presentation script median | 1.020 | 0.974 |
| Presentation script p95 | 4.152 | 1.761 |
| Presentation script p99 | 23.080 | 2.418 |
| Presentation script maximum | 311.668 | 66.325 |
| Whale activation maximum over 30 encounters | 63.177 | 0.122 |

These are Linux measurements on shared compute. Other runs shared the host. The baseline and candidate reached the same ship position and speed at each minute checkpoint. The pacing results above predate the final adjustment to lettering on secondary hulls and masthead pennants. A 60 FPS target allows 16.67 ms for an entire frame. There are still outliers. Separately, 30 synchronous saves on local disk took 3.62 ms median and 4.49 ms maximum. Save storage on a different machine can have different latency.

## Findings and checks

| Issue | Finding and correction | Test |
| --- | --- | --- |
| Fleet and weather CPU | All ships updated together every 0.09 s. Storm neighborhood caches periodically emptied completely. The scheduler distributes the same voyage time across frames, budgets distant wind samples and evicts old cache entries in batches. Ground weather builds incrementally. | Compare the replay above. Review the CSV during a real passage and note whale frames and spikes above 20 ms. |
| Camera | Simulation positions fed the eye and hull in discrete physics steps. Both now share an interpolated render pose in local coordinates. Mouse look remains immediate. | qa/corrective.gd tests 63 fractional poses for turning in place and moving at two speeds. Maximum local error was 0.008 mm. qa/hold_watch.gd checks stability and cargo falling after support removal. Comfort needs a human check. |
| Sky and deck shadows | The 24 × 24 grid swapped in a single frame. The eye also moved through the compressed weather map while walking. Generation is sliced and the field crossfades over six seconds. Walking on deck uses a local offset. Sky lighting is filtered, sunset follows the cell envelope and normal shadow tiers refresh interleaved rows. Resolution and the rain preference stay intact. | Three field transitions converged to the original unsliced target exactly. qa/cloud_watch.gd checks the cell envelope at 30, 60 and 120 Hz. Observe the horizon and deck through several changing banks. The source of every reported visible shadow jump is unconfirmed. |
| Whale | New meshes, materials, mist and particle emitters were created during the encounter. One whale and its effects are prepared during loading and reused. | The replay includes 30 activations, plus a separate rendered first encounter. Observe first spray and flukes on hardware with a cold shader cache. |
| Lantern | Hidden burner left the cage open. Wax extended 71 mm below the frame. A seated 78 mm candle and metal pan close the portable housing. | Geometry bounds checked. Day, night and underside views of the shared fixture inspected. Existing ship lantern tests passed. |
| Stern lettering | An explicit board and label on the flagstaff obstructed the helm. Paint uses a mask directly on the exterior hull mesh. Offset lettering clears the rudder on small craft. | Rendered the seven player and seven traffic sterns. Inspect the Boston ketch from astern and from the helm. |
| Flags | SVG marker stars failed during rasterization and flutter used only time. Explicit star polygons and stripes draw at 1.90 aspect ratio. Cloth orientation, droop and flutter follow apparent wind. | Count 50 stars and 13 stripes, exercise 12 apparent directions and calm on each of the 14 hull variants. |
| Hatch | Closed doors hid the hold and left an unframed aft edge on the ketch. The grating now looks into the hold and two end rails rise with the doors. | Compared the low gap and standing views. Open both leaves and walk down. No independent gray prop was identified. |
| Chart | Close zoom drew anchors at every port. The marker and new-hull stock now use the 13 registered regional builders. Ordinary ports previously offered a generic fallback for hull purchases. Refits remain available. | Checked inventory eligibility at all 185 ports. Zoom on Boston and Charleston. |
| Sailing | The ketch loses drive close to the apparent wind. No speed tuning changed. | At 14% sheet, full sail and zero cargo, equilibrium speed in knots at headings 260°, 270°, 280°, 291°, 170° was respectively 1.65, 2.81, 3.93, 5.08, 1.65 with 8 knots from 215°. With 9 knots from 230° it was 0.15, 1.20, 2.46, 3.85, 3.73. These are model checks. Cargo, turns and changing wind affect the actual voyage. |

The grill timer, land visibility, world scale and sailing model were left in place. Existing shutdown allocation warnings remain. The test suite does not establish flat memory use over several hours.

## Hardware acceptance

Use identical settings and resolution for both versions. On the Charleston to Saint Augustine passage, first stand at the helm, turn slowly, walk the deck, then repeat during a weather change and whale encounter. Record several minutes at each stage. Check wall p95, p99, maximum and the number of frames above 20 ms along with render CPU and GPU times. Report whether movement feels comfortable. A software Vulkan renderer is useful for exercising the pipeline, but its timings cannot certify the RX 580 or Windows frame pacing.

## Final source replay

After the secondary transom and masthead corrections, the same 108,000-step replay finished again. All 30 one-minute checkpoints matched the 0.6.3 positions and speeds. The final script timings are in [final.txt](profiles/final.txt). The test driver retains timing arrays, so the memory figures include measurement overhead. Engine-accounted memory increased from 1.15 GB at minute one to 1.17 GB at minute 29. This does not establish or exclude a long-term leak.

| Milliseconds | 0.6.3 | Final 0.6.4 source |
| --- | ---: | ---: |
| Physics p95 | 1.076 | 0.735 |
| Physics p99 | 1.747 | 1.030 |
| Physics maximum | 60.220 | 94.179 |
| Presentation p95 | 4.152 | 1.828 |
| Presentation p99 | 23.080 | 2.567 |
| Presentation maximum | 311.668 | 24.005 |
| Whale activation maximum | 63.177 | 0.208 |

## Rendered performance

The 360-frame paired runs used software Vulkan at a requested 384 × 216, recorded 299 frames after warm-up, and included the first whale. The runs preceded the small lettering adjustments to the other boats. In milliseconds, the render-device median rose from 162.80 to 196.08, p95 was 228.94 and 229.94, and p99 fell from 7859.07 to 277.74. Render CPU p95 was 1.58 and 1.46. Whole-frame medians were 170.26 and 204.35. Shader compilation and host load affect this renderer dramatically. Some long stalls remain. The short run includes too few encounters for a conclusion about typical frame pacing. No physical GPU was available. See [baseline](profiles/pairedgame.txt) and [candidate](profiles/pairedrc.txt). A separate diagnostic captures pass timings while temporarily toggling the ocean, clouds, ship, cargo simulation and precipitation.

## In-game images

The images are renderer captures from the playable scene and the fleet inspection. Lighting varies between the inspection and the voyage.

![Boston on the exterior stern](Boston-at-sea.jpg)

[Close view](Boston-transom.jpg) · [All 14 sterns](Fleet-sterns.jpg) · [American flag](American-ensign.jpg) · [Lantern before](Lantern-before.jpg) · [Day](Lantern-day.jpg) · [Night](Lantern-night.jpg) · [Hatch before](Hatch-before.jpg) · [Closed](Hatch-closed.jpg) · [Open](Hatch-open.jpg)

## Other regression results

The fuel tests verified 11 medium fish cooked on one grate and on four grates, burning while empty and resuming after load. The existing 20-minute measure and 80-minute capacity are unchanged. The legacy 0.4.42 suite returned 14 passes and one failure on the candidate. Its all-destinations test returned exactly the same failure on 0.6.3, with 144 exact endpoints and 1366 segments flagged by the older pilot's wetness check. This test predates the expanded world. It remains an open question whether any of those flags represent a current routing problem. No route logic changed. See [0.6.3](profiles/qbase442.txt) and [0.6.4](profiles/qpassage_442.txt). The current world suite and the specific test of anchor eligibility passed separately.

[0.6.3 component timings](profiles/render-passes-063.csv) and [0.6.4 component timings](profiles/render-passes-064.csv) use the same earlier voyage fixture with 12 cargo pieces, at 384 × 216 with software Vulkan. Each mode runs 24 frames and discards the first six after initialization. These short samples allow comparison of rendering components. Startup includes shader compilation. Avoid extrapolating the reported times to a physical GPU.

The fishing retrieval regression ran 64 pulls through the 30–70% range with zero stalled ticks. [Cloud transition video](Cloud-transition.mp4) shows an older saved storm cell retiring in the new renderer. The clip uses 55 half-second samples played at 3× speed. It illustrates the change of cloud coverage from a fixed viewpoint. It does not establish the appearance of deck shadows in every lighting condition.
