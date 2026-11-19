local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyView"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2274345734 or #src ~= 22644 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local TurnMath = require(script.Parent.TurnMath)", "local TurnMath = require(script.Parent.TurnMath)\n-- (2026-11-13, audit Modular) the loaded map's name: Shared.Types.Keys (one owner)\nlocal ACTIVE_MAP: string = (require(game:GetService(\"ReplicatedStorage\").Shared.Types.Keys) :: any).Instances.ActiveMap" })
table.insert(H, { "local function arenaBox(): (CFrame?, Vector3?)\n\tlocal map = Workspace:FindFirstChild(\"ActiveMap\")", "local function arenaBox(): (CFrame?, Vector3?)\n\tlocal map = Workspace:FindFirstChild(ACTIVE_MAP)" })
table.insert(H, { "\t\tmapRef = Workspace:FindFirstChild(\"ActiveMap\")", "\t\tmapRef = Workspace:FindFirstChild(ACTIVE_MAP)" })
table.insert(H, { "\t\t\tif Workspace:FindFirstChild(\"ActiveMap\") ~= mapRef then", "\t\t\tif Workspace:FindFirstChild(ACTIVE_MAP) ~= mapRef then" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1491552757 or #src ~= 22845 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2274345734 -> 1491552757 live=%d bytes=%d", PATH, sum(now), #now)
