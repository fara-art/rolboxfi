local UI = require("../src/shared/ClientUi")
local checks = 0

local function eq(actual, expected)
	assert(actual == expected, tostring(actual) .. " ~= " .. tostring(expected))
	checks += 1
end

for _, scale in { 0.45, 0.5, 0.6, 0.79, 1 } do
	assert(UI.tapSide(30, scale) * scale >= 44)
	assert(UI.tapSide(58, scale) * scale * 0.92 >= 44)
	checks += 2
end
eq(UI.tapSide(58, 1), 58)
eq(UI.tapSide(30, 0.5), 96)
eq(UI.hideHud(true, true), true)
eq(UI.hideHud(true, false), false)
eq(UI.hideHud(false, true), false)
eq(UI.showTutorial(true, false, false), true)
eq(UI.showTutorial(true, true, false), false)
eq(UI.showTutorial(true, false, true), false)
eq(UI.showTutorial(false, false, false), false)
eq(UI.tutorialStep(1, 0, true, false), 1)
eq(UI.tutorialStep(1, 1, false, false), 2)
eq(UI.tutorialStep(1, 1, true, false), 3)
eq(UI.tutorialStep(3, 1, true, true), 4)
eq(UI.tutorialStep(3, 1, false, false), 2)
eq(UI.tutorialStep(5, 0, false, false), 5)
eq(UI.tutorialStep(1, 0, true, true), 4)
for _, height in { 240, 320, 390, 844 } do
	local panel, center = UI.phoneWindow(height, 0.78, 48)
	assert((center - panel / 2) * height >= 55.999999)
	assert((center + panel / 2) * height <= height - 7.999999)
	checks += 2
end
local gate = UI.newPressGate()
gate:begin("finger1")
gate:begin("finger2")
eq(gate:release("finger1"), false)
eq(gate:isHeld(), true)
eq(gate:release("finger2"), true)
eq(gate:isHeld(), false)
eq(gate:release("finger2"), false)
gate:begin("mouse")
eq(gate:clear(), true)
eq(gate:isHeld(), false)
print("client UI policy: " .. checks .. " checks passed")
