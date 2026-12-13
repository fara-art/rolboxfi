"""Run the actual upgrade menu controller with lightweight GUI and server spies."""
from pathlib import Path
import subprocess
import sys
import tempfile

client = Path("src/client/Main.client.luau").read_text()
ui = Path("src/shared/ClientUi.luau").read_text()
section = client[client.index("---------------------------------------------------------------- Upgrades:"):client.index("---------------------------------------------------------------- Star Index")]
harness = '''
local UI = (function()
''' + ui + '''
end)()
local function record(...) return {...} end
local UDim2 = { new = record, fromOffset = record, fromScale = record }
local Vector2 = { new = record, zero = {0, 0} }
local EnumLeaf = setmetatable({}, { __index = function(_, k) return k end })
local Enum = setmetatable({}, { __index = function() return EnumLeaf end })
local color = {}
color.Lerp = function() return color end
local Color3 = { fromRGB = function() return color end }
local ColorSequence = { new = record }
local INK, GREY, WHITE, GOLD = color, color, color, color
local hud = { policy = UI, statBadge = function() end }
local objects, fired = {}, {}
local function make(class, props, children)
    props.Activated = { Connect = function(_, f) props.tap = f end }
    props.FindFirstChildOfClass = function(self) return self.line end
    props.line = {}
    props.class = class
    table.insert(objects, props)
    return props
end
local function corner() return {} end
local function stroke() return {} end
local function t(key, ...) return key end
local function text(props) return props end
local function btn(color, props, f)
    local b = make("Button", props)
    b.tap = f
    return b
end
local function clear(body)
    local retained = {}
    for _, o in objects do
        if o.Parent ~= body and o.class ~= "Button" and o.class ~= "UIGridLayout" then table.insert(retained, o) end
    end
    objects = retained
end
local function find(class, predicate, n)
    local i, found = 0, nil
    for _, o in objects do
        if o.class == class and (not predicate or predicate(o)) then
            i += 1
            if i == (n or 1) then found = o break end
        end
    end
    return assert(found)
end
local signal
local upgradesW = { frame = { Visible = true, FindFirstChildOfClass = function() return {} end },
    body = { AbsoluteSize = { X = 380 }, GetPropertyChangedSignal = function() return {
        Connect = function(_, cb) signal = cb end,
    } end },
    close = {}, title = {}, titleIcon = {}, fit = 0.5 }
local renderers = {}
local state = { cash = 75, luckLevel = 0, rollSpeedLevel = 0, multiRollLevel = 0, floors = 1, rebirthTokens = 0 }
local Format = { number = tostring }
local Config = { LuckPerLevel = 0.75, MaxLuckLevel = math.huge, MaxRollSpeedLevel = 10, MaxMultiRollLevel = 4,
    MaxFloors = 8, LuckCost = function() return 100 end, RollCooldown = function(l) return 1-0.1*l end,
    RollSpeedCost = function() return 500 end, MultiRollCost = function() return 700 end, FloorCost = function() return 1000 end,
    RebirthUpCost = function() return 2 end, RebirthUp = function() return 0 end,
    RebirthUpgrades = { { id = "luck", icon = "luck", max = 20, per = 0.25 } } }
local ActionEv = { FireServer = function(_, ...) table.insert(fired, {...}) end }
''' + section + '''
renderers[upgradesW]()
assert(find("UIGridLayout").FillDirectionMaxCells == 1)
upgradesW.body.AbsoluteSize.X = 600
signal()
assert(find("UIGridLayout").FillDirectionMaxCells == 2)
local buy = find("Button", function(o) return o.Text == "$100" end)
local max = find("Button", function(o) return o.Text == "upMaxBtn" end)
assert(buy.Interactable == false and max.Interactable == false and buy.Size[4]*upgradesW.fit >= 48)
buy.tap()
assert(#fired == 0)
state.cash = 100
hud.refreshUpgradeBalance()
assert(buy.Interactable and max.Interactable)
buy.tap()
assert(fired[1][1] == "BuyLuck")
max.tap()
assert(fired[2][1] == "BuyMax" and fired[2][2] == "BuyLuck")
local tab = find("TextButton", nil, 2)
tab.tap()
local token = find("Button", function(o) return o.Text == "tokensCost" end)
assert(not token.Interactable)
state.rebirthTokens = 2
hud.refreshUpgradeBalance()
assert(token.Interactable)
token.tap()
assert(fired[3][1] == "BuyRebirthUp" and fired[3][2] == "luck")
print("Upgrade controller: phone grid, large touch controls, live affordability, Buy / MAX, tabs, token purchase")
'''
with tempfile.TemporaryDirectory() as d:
    p = Path(d) / "menu.luau"
    p.write_text(harness)
    subprocess.run([sys.argv[1] if len(sys.argv) > 1 else "luau", str(p)], check=True)
