# Port Royal Atlantic · 0.6.4 Playtest 9.2

Extract the full Windows x64 ZIP and launch **PortRoyalAtlantic.exe**. Choose **Continue** to resume your existing career.

## BUG-001 · Navigation HUD

The hotbar clearance change in Playtest 8.2 placed the right edge of the navigation panel at 78% of the viewport width, minus a small margin. Playtest 9.1 inherited the anchor. The panel stretched even when the manifest was empty.

The bottom-left panel now measures the six navigation columns once using their original fonts, padding and spacing. Longer prompts wrap upward. The bottom and left margins stay fixed as wind, speed, sail trim, FPS and cargo text change.

## Verification

See **Review/Playtest9.2** for the two Port Morant captures at 1920 × 986 and the window-size checks. Godot rendered both game packs with software OpenGL. The FPS counter in those captures reflects the capture machine. **ACCEPTANCE-9.2.txt** records the native Windows executable checks.

Freight coverage includes a populated 8.2 career, a single contract, simultaneous contracts for different ports and a saved order with the existing remaining-stop field set. Playtest 9.1 generates single-destination offers. The remaining-stop case uses a test fixture because the released board has no separate multi-stop booking flow.
