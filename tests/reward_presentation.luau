local UI = require("../src/shared/ClientUi")
local checks = 0
local function eq(a, b)
	assert(a == b, tostring(a) .. " ~= " .. tostring(b))
	checks += 1
end
local rewards = { { rolls = 50 }, { rolls = 100 }, { rolls = 250 } }
local ready, target, progress = UI.milestoneSummary(rewards, {}, 0)
eq(ready, 0)
eq(target, 50)
eq(progress, 0)
ready, target, progress = UI.milestoneSummary(rewards, { ["1"] = true }, 150)
eq(ready, 1)
eq(target, 250)
eq(progress, 1/3)
ready, target, progress = UI.milestoneSummary(rewards, { ["1"] = true, ["2"] = true, ["3"] = true }, 250)
eq(ready, 0)
eq(target, nil)
eq(progress, 1)
eq(UI.milestoneStatus(50, true, 0), "claimed")
eq(UI.milestoneStatus(50, false, 49), "locked")
eq(UI.milestoneStatus(50, false, 50), "ready")
local normal = UI.revealStyle(false, false, false, false)
local big = UI.revealStyle(true, false, false, false)
local global = UI.revealStyle(true, true, false, false)
local reduced = UI.revealStyle(true, true, false, true)
local phone = UI.revealStyle(true, true, true, false)
assert(normal.particles < big.particles and big.particles < global.particles)
assert(phone.particles < global.particles)
eq(reduced.particles, 0)
eq(reduced.rings, 0)
eq(reduced.intro, 0)
for _, width in { 200, 320, 390, 600, 1000 } do
	for _, count in { 1, 3, 10, 50 } do
		local c, w = UI.crateGrid(width, count)
		assert(c <= count and c <= 5 and c >= 1)
		assert(w >= 50 and c * w + (c - 1) * 8 <= width)
		checks += 2
	end
end
print("reward presentation: " .. checks .. " checks passed")
