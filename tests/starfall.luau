local UI = require("../src/shared/ClientUi")
local checks = 0
local function check(ok, msg)
	assert(ok, msg)
	checks += 1
end
local profiles = {}
for _, tier in { "common", "rare", "ultra", "global" } do
	local p = UI.starfallStyle(tier, false, false, 1)
	local phone = UI.starfallStyle(tier, true, false, 1)
	local reduced = UI.starfallStyle(tier, true, true, 1)
	profiles[tier] = p
	check(p.flight > 0 and p.hold > 0, "approach follows by reveal")
	check(phone.sparks < p.sparks and phone.trails < p.trails, "mobile particle budget")
	check(reduced.flight == 0 and reduced.sparks == 0 and reduced.trails == 0, "no motion in accessible mode")
end
check(profiles.common.flight < profiles.rare.flight and profiles.rare.flight < profiles.ultra.flight and profiles.ultra.flight < profiles.global.flight, "rarity escalates")
check(UI.starfallStyle("common", false, false, 0.15).flight < profiles.common.flight, "faster rolls play shorter intro")
local x0, y0, s0 = UI.starfallPosition(0)
local x, y, s = UI.starfallPosition(1)
check(x0 > 0.8 and y0 < 0 and s0 < 0.12, "first frame should start far above screen")
check(x == 0.5 and y == 0.57 and s == 1, "meteor strikes screen centre")
local _, middleY, middleScale = UI.starfallPosition(0.5)
check(middleY > y0 and middleY < y and middleScale > s0 and middleScale < s, "grows during approach")
check(select(3, UI.starfallPosition(9)) == 1, "overshoot safely clamps")
check(profiles.common.blackout == 1.5 and profiles.global.blackout == 1.5, "1.5 second opening blackout")
local noMotion = UI.starfallStyle("ultra", false, true, 1)
check(noMotion.blackout == 0 and noMotion.pulse == 0, "blackout and pulse are bypassed for reduced motion")
local duration = profiles.rare.pulse
check(duration >= 0.25 and UI.starfallPulse(0, duration) == 0 and UI.starfallPulse(duration, duration) == 0, "one soft pulse")
local previous = 0
for i = 0, 40 do
	local opacity = UI.starfallPulse(duration * i / 40, duration)
	check(opacity >= 0 and opacity <= 0.20, "bounded brightness")
	check(if i <= 20 then opacity >= previous else opacity <= previous, "single peak, no oscillation")
	previous = opacity
end
print("starfall: " .. checks .. " checks passed")
