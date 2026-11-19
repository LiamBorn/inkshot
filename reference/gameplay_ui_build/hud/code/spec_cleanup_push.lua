local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local spec = game.ServerStorage.Tests.Hud["FinalV5Hud.spec"]
local src = spec.Source
assert(#src == 23217 and sum(src) == 1491664222, "spec changed: " .. #src .. " " .. sum(src))
local EDITS = {
{ "type Rig = { Host: Folder, Gui: ScreenGui, Root: any, Store: any, Hud: any, Motion: any, Melee: any, T: number, S0: number }\nlocal function rig(", "type Rig = { Host: Folder, Gui: ScreenGui, Root: any, Store: any, Hud: any, Motion: any, Melee: any, T: number, S0: number }\nlocal open: { Rig } = {} -- every rig not yet done: a failing case's copies are removed after it (afterEach)\nlocal function rig(" },
{ "\tlocal hud = HudNew.new({ Gui = gui, Store = store, Motion = motion, Melee = melee, Actions = {} :: any } :: any)\n\treturn { Host = host, Gui = gui, Root = gui:FindFirstChild(\"Screen\"), Store = store, Hud = hud, Motion = motion, Melee = melee, T = 0, S0 = Workspace:GetServerTimeNow() }\nend", "\tlocal hud = HudNew.new({ Gui = gui, Store = store, Motion = motion, Melee = melee, Actions = {} :: any } :: any)\n\tlocal made: Rig = { Host = host, Gui = gui, Root = gui:FindFirstChild(\"Screen\"), Store = store, Hud = hud, Motion = motion, Melee = melee, T = 0, S0 = Workspace:GetServerTimeNow() }\n\ttable.insert(open, made)\n\treturn made\nend" },
{ "local function done(r: Rig)\n\tr.Hud:Destroy()\n\tr.Host:Destroy()\nend", "local function done(r: Rig)\n\tlocal at = table.find(open, r)\n\tif at ~= nil then\n\t\ttable.remove(open, at)\n\tend\n\tif r.Hud ~= nil then\n\t\tpcall(r.Hud.Destroy, r.Hud)\n\tend\n\tr.Host:Destroy()\nend" },
{ "return function(t: TestKit.Context)\n\tt.describe(\"FinalV5Hud\", function()\n", "return function(t: TestKit.Context)\n\tt.describe(\"FinalV5Hud\", function()\n\t\tt.afterEach(function()\n\t\t\twhile #open > 0 do\n\t\t\t\tdone(open[#open])\n\t\t\tend\n\t\tend)\n" },
{ "\t\t\tdone(r2)\n\t\t\tr.Hud:Destroy()\n\t\t\tr.Motion:Reland(7)\n\t\t\tt.expect(r.Motion:Inspect().RelandAt).toBe(7)\n\t\t\tr.Host:Destroy()\n\t\tend)", "\t\t\tdone(r2)\n\t\t\tr.Hud:Destroy()\n\t\t\tr.Hud = nil\n\t\t\tr.Motion:Reland(7)\n\t\t\tt.expect(r.Motion:Inspect().RelandAt).toBe(7)\n\t\t\tdone(r)\n\t\tend)" },
}
for i, e in EDITS do
 local a, b = string.find(src, e[1], 1, true)
 assert(a ~= nil, "edit " .. i .. " not found")
 assert(string.find(src, e[1], b + 1, true) == nil, "edit " .. i .. " not unique")
 src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, b + 1)
end
assert(loadstring(src) ~= nil, "compile")
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return src end)
local junk = game.ServerStorage:FindFirstChild("FinalV5HudSpec")
while junk do junk:Destroy() junk = game.ServerStorage:FindFirstChild("FinalV5HudSpec") end
return string.format("%d %d (want 23586 1580436524)", #spec.Source, sum(spec.Source))
