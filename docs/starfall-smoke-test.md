# Starfall test build

This is a test place, not a production publish. Open the `.rbxlx` in Roblox Studio, then click **Play**. Do not enable Studio access to the live DataStore just for these checks.

1. Click **Roll**. The map and HUD should be covered edge-to-edge by a dark star field, with a bright comet arriving from the upper right. Its shockwave is followed by the actual server-selected star and its odds. A tap skips the travel; it does not reroll. Check that the star is in the inventory afterwards.
2. With two test players, open **Admin → Events → Test global reveal** and select a rare item. Check that both players see the stronger version and that the world camera does not move. In ordinary play, the discoverer sees their own roll only once. Other players still receive a rarity announcement if their settings allow it.
3. Check in phone portrait and landscape emulation. The background should reach the edges, the result must remain centred, and text and the close button should fit. Enable Roblox's reduced motion (or the game's setting) and verify that the moving effects are bypassed. With the full-screen roll animation disabled, your own roll still yields a short result notice. Auto-roll uses short notices for common drops.
4. The luck upgrade increases base luck by 0.75 per level (previously 0.5). Verify that the bar shows a single x3 lucky star on the 25th roll, or the 12th with Lucky Hunter already owned. With multi-roll, the threshold counts individual stars, as before. No need to purchase a pass to test this: the deterministic tests cover the pass cadence.
5. Check top income, luck and rebirth badges and both upgrade tabs. Check a multi-roll and verify the counts and inventory; the result highlights the rarest drop.
