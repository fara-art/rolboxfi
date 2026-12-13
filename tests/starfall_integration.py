"""Exercise the actual client cinematic controller with synthetic GUI and time."""
from pathlib import Path
import subprocess
import sys
import tempfile

client = Path("src/client/Main.client.luau").read_text()
ui = Path("src/shared/ClientUi.luau").read_text()
section = client[client.index("---------------------------------------------------------------- Starfall:"):client.index("---------------------------------------------------------------- Sprint:")]
harness = '''
local ClientUi = (function()
''' + ui + '''
end)()
local deferred = {}
local blackout, blink, blackFrames, blinkFrames = nil, nil, 0, 0
local now = 0
local os = { clock = function() return now end }
local task = {
    spawn = function(f) table.insert(deferred, f) end,
    delay = function(duration, f) assert(duration > 0) table.insert(deferred, f) end,
    wait = function(duration) now += duration end,
}
local EnumLeaf = setmetatable({}, { __index = function(_, k) return k end })
local Enum = setmetatable({}, { __index = function() return EnumLeaf end })
local function record(...) return {...} end
local UDim2 = { fromScale = record, fromOffset = record, new = record }
local UDim = { new = record }
local Vector2 = { new = function(x, y) return { X = x, Y = y } end }
local color = {}
color.Lerp = function() return color end
local WHITE, GOLD = color, color
local Color3 = { fromRGB = function() return color end }
local ColorSequence = { new = record }
local ColorSequenceKeypoint = { new = record }
local NumberSequence = { new = record }
local NumberSequenceKeypoint = { new = record }
local gui = { Parent = {} }
local player = { UserId = 123 }
local state = { settings = {} }
local reduced, shown, overlay, usedKey, globalCallback, guiParent, frames, lastTween = false, 0, nil, nil, nil, nil, 0, 0
local hud = { policy = ClientUi, reduceMotion = function() return reduced end, phone = false }
local function make(class, props, children)
    props.AbsoluteSize = Vector2.new(960, 540)
    props.Destroy = function(self) self.destroyed = true end
    props.Activated = { Connect = function(_, f) props.tap = f end }
    if props.Name == "Starfall" then overlay = props end
    if props.Name == "StarfallCinematic" then guiParent = props end
    if props.Name == "IntroBlackout" then blackout = props end
    if props.Name == "ImpactBlink" then blink = props end
    return props
end
local TweenInfo = { new = record }
local TweenService = { Create = function(_, element, info, properties)
    return { Play = function() lastTween += 1 end }
end }
local RunService = { RenderStepped = { Wait = function() frames += 1
    now += 1/60
    assert(shown == 0)
    if blackout and blackout.BackgroundTransparency == 0 and not blink then blackFrames += 1 end
    if blink and not blink.destroyed and blink.BackgroundTransparency < 1 then
        assert(blink.BackgroundTransparency >= 0.80)
        blinkFrames += 1
    end end } }
local workspace = { CurrentCamera = { ViewportSize = Vector2.new(960, 540) } }
local function stroke() return {} end
local function shade() return color end
local function t(key, ...) return key end
local function text(props) return props end
local function btn() end
local function starIcon(star, mutation, props)
    shown += 1
    usedKey = star.id
    return props
end
local function playSfx() end
local Config = { Sounds = { GlobalRare = "", Rebirth = "x" } }
local Format = { number = tostring }
local Lang = { item = function(_, key) return key end }
local Items = { parse = function(key) return { id = key, color = color }, { id = "normal", color = color } end }
local GlobalRareEv = { OnClientEvent = { Connect = function(_, f) globalCallback = f end } }
local function run()
    local f = table.remove(deferred, 1)
    assert(f)
    f()
end
''' + section + '''
assert(guiParent.ScreenInsets == "None" and guiParent.ClipToDeviceSafeArea == false)
assert(guiParent.Parent == gui.Parent and guiParent.DisplayOrder > 0)
globalCallback("me", "own", 10000000, player.UserId)
assert(not hud.revealActive and #deferred == 0)
hud.starfall("actualServerResult", 10000000, "rare", nil, 3, 1)
assert(hud.revealActive and overlay.Size[1] == 1 and overlay.Size[2] == 1 and shown == 0)
run()
assert(shown == 1 and usedKey == "actualServerResult" and frames > 140 and lastTween > 10)
assert(blackFrames >= 65 and blinkFrames >= 15)
run() -- destroy the faded blackout layer
local first = overlay
run()
assert(first.destroyed and not hud.revealActive)
shown, frames, lastTween, reduced = 0, 0, 0, true
globalCallback("someone", "other", 10000000, 555)
run()
assert(shown == 1 and usedKey == "other" and frames == 0 and lastTween == 0)
overlay.tap()
assert(not hud.revealActive)
run()
shown, frames, lastTween, reduced = 0, 0, 0, false
hud.starfall("skip", 10, "common")
overlay.tap()
run()
assert(shown == 1 and usedKey == "skip" and frames == 0 and lastTween == 0)
run()
hud.crateActive = true
globalCallback("someone", "queue", 10000000, 555)
assert(hud.pendingReveal.key == "queue" and not hud.revealActive)
hud.crateActive = false
hud.resumeReveal()
assert(hud.revealActive and hud.pendingReveal == nil)
print("Starfall integration: fullscreen, sustained blackout, bounded blink, deferred real result, cleanup, reduced motion and skip")
'''
with tempfile.TemporaryDirectory() as d:
    p = Path(d) / "starfall.luau"
    p.write_text(harness)
    subprocess.run([sys.argv[1] if len(sys.argv) > 1 else "luau", str(p)], check=True)
