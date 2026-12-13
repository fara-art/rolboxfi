# Star RNG upgrade workshop

Open the test place in Roblox Studio, then **Play → Upgrades**. The production place has not been published.

- Desktop: buy cards are two per row when at least 480 screen pixels fit. Smaller screens: one card per row, a scrollable card area and larger touch buttons. Tabs and close remain above the card list.
- Cash and Rebirth use the original server purchase actions and prices. Verify Buy, MAX, locked and fully upgraded cards; changing cash enables a purchase without resetting the scroller.
- The separate icon archive has 9 transparent 256x256 PNGs. Upload the individual PNGs to Roblox under the game's owner, then put each image ID in the matching entry of `Config.UpgradeIconAssets` (`ReplicatedStorage → Shared → Config` in the place, or `src/shared/Config.luau` in the repo). A plain numeric string or a `rbxassetid://...` string is accepted. Blank uses the native Star RNG image from `Config.UiIcons`. You do not need to upload anything to use the native set. This build does not use any unpublished or invented IDs.
- `luck`, `bolt`, `dice2`, `build`, and `upgrades` are used in the workshop. `income`, `luck`, and `rebirth` are used in the top HUD. `coins` and `pets` are used where relevant in the workshop.
- In Studio with the default cash balance, test one affordable purchase, a disabled purchase, and a MAX purchase; use the Admin panel to give test cash if needed. Do not connect Studio to production saves to test.
