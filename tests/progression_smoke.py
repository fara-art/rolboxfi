"""Load the actual shared game modules with visual-only Roblox type stubs."""
from pathlib import Path
import re
import subprocess
import sys
import tempfile

modules = {}
for name in "Stars Mutations Items Odds Config Constellations Evolution Sky".split():
    code = Path(f"src/shared/{name}.luau").read_text()
    modules[name] = re.sub(r'require\(script\.Parent\.(\w+)\)', r'loadShared("\1")', code)

harness = '''
local Color3 = { fromRGB = function(r, g, b) return {r, g, b} end }
local Enum = { Material = setmetatable({}, { __index = function(_, k) return k end }) }
local factories, cache = {}, {}
local function loadShared(name)
    if not cache[name] then cache[name] = factories[name]() end
    return cache[name]
end
'''
for name, code in modules.items():
    harness += f'\nfactories["{name}"] = function()\n{code}\nend\n'
harness += '''
local Config, Items, Odds, Stars, Sky, Evolution
    = loadShared("Config"), loadShared("Items"), loadShared("Odds"), loadShared("Stars"), loadShared("Sky"), loadShared("Evolution")
local checks = 0
local function check(ok, message)
    checks += 1
    assert(ok, message)
end
local seen = {}
for _, star in Stars.List do
    check(not seen[star.id], "duplicate star ID")
    check(star.chance >= 1 and star.income > 0, "invalid star data")
    seen[star.id] = true
end
for _, season in { false, 1, 2, 3 } do
    local id = if season then season else nil
    local previous = 0
    for _, star in Odds.list(id) do
        check(star.chance >= previous, "unordered seasonal odds")
        check(not star.season or star.season == id, "wrong seasonal pool")
        previous = star.chance
    end
    for _, luck in { 1, 10, 1000000, 1000000000000 } do
        local total = 0
        for _, p in Odds.exact(luck, id) do
            check(p >= 0 and p <= 1, "invalid probability")
            total += p
        end
        check(math.abs(total - 1) < 1e-10, "odds do not sum to one")
    end
end
check(Config.LuckPerLevel == 0.75, "luck per level boosted")
check(Config.LuckyRoll.mult == 3 and Config.LuckyEvery({}) == 25, "boosted lucky charge")
check(Config.LuckyEvery({ LuckyHunter = true }) == 12, "paid pass retains faster charge")
local left, fill = Config.LuckyCharge(49, {})
check(left == 1 and fill == 24/25, "old saved charge must not display negative remaining rolls")
left, fill = Config.LuckyCharge(11, { LuckyHunter = true })
check(left == 1 and fill == 11/12, "pass HUD uses server cadence")
local charge, boost = Config.AdvanceLuckyRoll(49, {})
check(charge == 0 and boost == 3, "old saved progress applies one boost")
charge, boost = Config.AdvanceLuckyRoll(charge, {})
check(charge == 1 and boost == 1, "no duplicated boost")
charge, boost = Config.AdvanceLuckyRoll(11, { LuckyHunter = true })
check(charge == 0 and boost == 3, "Hunter boosts at the HUD threshold")
local prev = 0
for _, milestone in Config.RollMilestones do
    check(milestone.rolls > prev, "non-increasing milestones")
    check(not milestone.item or Items.parse(milestone.item) ~= nil, "bad milestone star")
    prev = milestone.rolls
end
for _, set in Config.ConstellationSets do
    for _, id in set.stars do
        check(Items.parse(id) ~= nil, "museum set includes a missing star")
    end
end
local rng = { NextNumber = function() return 1 end }
local rolled = Odds.roll(1, rng)
check(rolled == Stars.List[1], "the fallback roll must be the starter star")
local spot = Sky.key(1, 1)
check(Sky.evaluate({}, Config.StartGridSize, {}).income == 0, "empty museum should not generate income")
local grid = { [spot] = { id = Items.key(rolled.id), age = 0 } }
local income = Sky.evaluate(grid, Config.StartGridSize, { [spot] = "stone" }).income
check(income > 0 and income == rolled.income * Evolution.mult(0), "first placed star must generate income")
local gold = Sky.evaluate(grid, Config.StartGridSize, { [spot] = "gold" }).income
check(gold > income, "better stand should increase income")
print("progression, season odds, rewards and museum: " .. checks .. " assertions passed")
'''
with tempfile.TemporaryDirectory() as d:
    p=Path(d)/"test.luau"
    p.write_text(harness)
    subprocess.run([sys.argv[1] if len(sys.argv)>1 else "luau",str(p)],check=True)
