"""Check that the actual badge renderer reuses Star RNG image IDs by default."""
from pathlib import Path
import subprocess
import sys
import tempfile

client = Path("src/client/Main.client.luau").read_text()
config = Path("src/shared/Config.luau").read_text()
policy = Path("src/shared/ClientUi.luau").read_text()
cfg = config[config.index("Config.UiIcons ="):config.index("-- Audio (")]
ui_icon = client[client.index("local function uiIcon"):client.index("-- Chunky cartoon button")]
badge = client[client.index("-- Original vector-style badges"):client.index("---------------------------------------------------------------- Header")]

harness = '''
local UI = (function()
''' + policy + '''
end)()
local Config = {}
local hud = { policy = UI }
local color = {}
local Color3 = { fromRGB = function() return color end }
local Enum = { ScaleType = { Fit = "Fit" } }
local function make(class, props) return { class = class, props = props } end
''' + cfg + ui_icon + badge + '''
for _, name in { "income", "luck", "rebirth", "upgrades", "bolt", "dice2", "build", "coins", "pets" } do
    local actual = hud.statBadge(name, {})
    assert(actual.class == "ImageLabel", name .. " is not using the native image")
    assert(actual.props.Image == "rbxassetid://" .. Config.UiIcons[name], name .. " uses the wrong image")
end
Config.UpgradeIconAssets.luck = "12345678"
assert(hud.statBadge("luck", {}).props.Image == "rbxassetid://12345678")
Config.UpgradeIconAssets.luck = "invalid"
assert(hud.statBadge("luck", {}).props.Image == "rbxassetid://" .. Config.UiIcons.luck)
print("Native icon bindings: nine existing IDs, custom precedence, invalid custom fallback")
'''
with tempfile.TemporaryDirectory() as d:
    p = Path(d) / "native_icons.luau"
    p.write_text(harness)
    subprocess.run([sys.argv[1] if len(sys.argv)>1 else "luau",str(p)],check=True)
