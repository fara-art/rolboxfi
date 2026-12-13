# Star RNG: mobile smoke test

Open `ConstellationsRNG.rbxlx` locally in Roblox Studio. Use Play plus the device emulator; do not enable production DataStore access for an isolated test. Repeat in English and Russian.

1. With fresh progress, do one roll. The tutorial should point to a free museum (or skip that step if one is already claimed).
2. Claim a museum, walk to a pedestal and use the on-screen prompt. Select the star. The tutorial should now show current cash per second.
3. On a small phone in portrait and landscape, open and close Inventory, Shop and Settings. Check that the title and close button stay visible, and that roll controls return after closing the menu.
4. Switch Settings → Interface between Auto, Phone and PC with a menu open. Check close, scroll and selection in each mode.
5. On a physical phone, keep one finger down and release a second finger while a panel receives a state refresh. The refreshed content should wait until the last pointer is released.
6. Verify existing progress, rare reveal, trading and purchase flows in a private test environment before publishing. Do not buy with Robux during a smoke test.

Offline checks: `luau tests/client_ui.luau`, compile `src/*/*.luau`, run the three existing source checks, then `python3 tools/build_place.py`. These checks do not replace playtesting.
