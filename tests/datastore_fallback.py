"""Run DataService unchanged under a stub Roblox host; no network or live saves."""
from pathlib import Path
import subprocess
import sys
import tempfile

source = Path("src/server/DataService.luau").read_text()
harness = """
local writes = 0
local failRead = true
local studio = true
local existing = nil
local player = { UserId = 42, kicks = 0 }
function player:Kick(_) self.kicks += 1 end
local store = {
    GetAsync = function()
        if failRead then error("test read failure") end
        return existing
    end,
    SetAsync = function(_, _, _) writes += 1 end
}
local services = {
    DataStoreService = { GetDataStore = function() return store end },
    Players = {},
    RunService = { IsStudio = function() return studio end },
    ReplicatedStorage = { Shared = { Config = {} } },
}
local game = { GetService = function(_, name) return services[name] end, BindToClose = function() end }
local require = function(_) return { StartGridSize = 9 } end
local task = { spawn = function() end, wait = function() end }
local warn = function() end
local function dataService()
"""
checks = """
end
local service = dataService()
assert(service.load(player) ~= nil, "Studio should still allow an offline test")
service.save(player)
service.release(player)
assert(writes == 0, "offline Studio data must never overwrite stored progress")
failRead = false
assert(service.load(player).cash == 0, "new accounts still load")
service.save(player)
assert(writes == 1, "successfully loaded new accounts still save")
service.release(player)
assert(writes == 2, "leaving must save valid sessions")
service.save(player)
assert(writes == 2, "released sessions are not writable")
existing = { cash = 91 }
assert(service.load(player).cash == 91)
service.release(player)
assert(writes == 3, "existing accounts still save")
failRead, studio = true, false
assert(service.load(player) == nil and player.kicks == 1, "failed production loads still stop")
service.save(player)
assert(writes == 3, "failed production loads must never write")
print("DataStore fallback: 10 assertions passed")
"""
with tempfile.TemporaryDirectory() as d:
    script = Path(d) / "check.luau"
    script.write_text(harness + source + checks)
    subprocess.run([sys.argv[1] if len(sys.argv) > 1 else "luau", str(script)], check=True)
