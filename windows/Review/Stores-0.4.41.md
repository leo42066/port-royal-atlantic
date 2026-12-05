# Fishing and ship’s stores · 0.4.41

## Pulling from 30% to 70% tension

The 0.4.40 fight eased in a stroke over 0.42 seconds. During an outward run it cut the resulting gain to 22% and subtracted a loss proportional to the fish’s force. This could send retrieval backward throughout a steady pull.

Both the fight script and its tuning now match v0.4.28 byte for byte. A held pull in the steady band starts retrieving immediately. Releasing above the slack band keeps your progress. Tapping can work again. The later steady idle rod, automatic baiting, inventory and controls remain in place.

In qa/angling.gd a sloop at Passage Fort hooks a fish and resumes from a save. The test then sets a reproducible mahi-mahi fight with seed 24, ready to turn away, at 25% retrieval. It sends the left mouse button through the game's input system, from 30% tension until the first tick at or above 70%. The displayed retrieval ended at 21% on the published 0.4.40 pack and 45% on 0.4.41. This is a controlled example. Wild catches vary.

In qa/reel_watch.gd the same starting conditions across 64 seeds gave a median loss of 3.35 percentage points on 0.4.40. Every held tick advanced on 0.4.41, with gains from 11.12 to 29.14 points (middle trial 17.17). The test measures the complete pull.

## Water and storage

Hold a provision water barrel with G, tip it with T and stand it upright with T. Flow from the opening and positional pouring audio follow the water actually being lost. A barrel set down sideways keeps draining, with a stream and droplets until empty. Freight barrels are unaffected. See Licenses/Cask-pour.txt for the CC0 recording and edits.

Press F at your chest. Choose a stack in your bag or the chest, type a quantity or use the plus and minus buttons, then stow or take. A separate button moves the entire stack. Both lists use inventory art including the new charcoal illustration. No changes to chest capacity, prices or save format.

## Checks and limits

Godot 4.7.2 on Linux loaded the game pack included in the Windows folder. The angling, reel_watch, stores_watch, voyage_two, hold_watch and cargo checks completed. Angling covers bait, casting from different locations, retrieving one catch, resuming, slack, breaking and cancelling. The fixed-step check compares 30, 60 and 144 FPS inputs.

In the ketch hold we recorded a full barrel, a sustained spill and righting it. The test measured eight drinks lost over two seconds fully sideways, silence upright and empty, and a stream reaching the hold floor. The clip isolates ship equipment audio. The chest test moved four of twelve charcoal, rejected an excessive quantity and took back a stack without duplication. The recording uses the Compatibility renderer. No new puddle simulation was added.

Native Windows execution, the sound mix on the player's speakers and RX 580 performance remain unverified. Godot reported resource warnings at teardown. One repeated angling run failed several casting setup checks following cancellation. The rerun with a unique save directory passed. The cause of that intermittent result is unconfirmed.
