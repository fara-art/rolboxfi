local UI = require("../src/shared/ClientUi")
local checks = 0
for _, p in {{320,1}, {390,1}, {500,2}, {1200,2}} do
	assert(UI.upgradeColumns(p[1]) == p[2])
	checks += 1
end
for _, layout in {{0,true,"max",1}, {0,false,"locked",0}, {75,false,"locked",0.75}, {100,false,"ready",1}, {900,false,"ready",1}} do
	local status, fraction = UI.upgradeAvailability(layout[1], 100, layout[2])
	assert(status == layout[3] and fraction == layout[4])
	checks += 1
end
assert(UI.upgradeAsset("") == nil and UI.upgradeAsset("0") == nil and UI.upgradeAsset("not an asset") == nil)
assert(UI.upgradeAsset(12345) == "rbxassetid://12345" and UI.upgradeAsset("rbxassetid://12345") == "rbxassetid://12345")
print("Upgrade menu policies: " .. (checks + 2) .. " checks passed")
