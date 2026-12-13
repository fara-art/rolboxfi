# Star RNG test candidate

Built on the mobile-polish branch. Open `ConstellationsRNG.rbxlx` in Roblox Studio. This is a local/test place, not a published update.

## Changes and boundaries
- Original cosmic reward cards inspired by Folk Toybox. Uses only this game's existing art, translation and server claim action. No third-party assets or demo gameplay code are bundled.
- Rare reveals keep the current rarity thresholds; animations and particle counts are limited. Phone mode uses fewer particles and Reduced Motion removes their movement. The screen does not strobe or move the camera.
- Crate results are scrollable and processed one batch at a time. This does not change crate contents, odds, price, or when the server grants inventory.
- Studio test sessions that failed to read persistent data cannot write their temporary defaults. Successfully loaded accounts keep the same save format and behavior.

## Check in Studio before publishing
1. Open a local copy with Studio API Services off. Play once in English and Russian; roll, claim a museum and place a star. Make sure income appears.
2. On portrait and landscape phones, open the Inventory, Rewards, Shop and Settings and check text, notches, toolbar and close buttons. Rotate with each open. Test touch scroll and a long Cyrillic name.
3. With suitably seeded test progress in an isolated place, claim a milestone and confirm the server grants it once; check ready, locked and claimed rows. Do not spend real Robux.
4. Use a private test case with 1, 10 and 50 crate rewards; scroll to the end and check successive claims are displayed in order. Test a rare reveal at the same time and check that all crate results remain accessible.
5. Turn on Reduced Motion in Roblox or in the game. Rare name, odds and close action should remain visible. Inspect Output for errors in both modes.
6. In an isolated test experience with a dedicated DataStore, verify old saves and rejoin. Do not enable live DataStore access for an offline smoke test.
7. Use a real phone for a longer session, with several museum lights/reveals and a full results grid. Record load time, frame stability and any text/control overlap. The offline checks do not prove device performance, persistence in production, or purchase delivery.

References used as design guidance: [LihFolk Vault V2](https://github.com/lihfolk-cy/v2-vault), [Roblox ScreenGui](https://create.roblox.com/docs/reference/engine/classes/ScreenGui), [Roblox GuiService](https://create.roblox.com/docs/reference/engine/classes/GuiService).
