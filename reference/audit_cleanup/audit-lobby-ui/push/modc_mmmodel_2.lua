local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.MatchmakingModel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1815290092 or #src ~= 30163 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)", "local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)\nlocal Format = require(ReplicatedStorage.Shared.Utilities.Format) :: any -- (2026-11-13, audit Modular) the clock's owner" })
table.insert(H, { "function Model.clock(seconds: number): string\n\tlocal total = math.max(0, math.floor(seconds))\n\treturn string.format(\"%d:%02d\", total // 60, total % 60)\nend", "function Model.clock(seconds: number): string\n\treturn Format.clock(seconds) -- (audit Modular) Shared.Utilities.Format, the same \"m:ss\"\nend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4083142430 or #src ~= 30269 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1815290092 -> 4083142430 live=%d bytes=%d", PATH, sum(now), #now)
