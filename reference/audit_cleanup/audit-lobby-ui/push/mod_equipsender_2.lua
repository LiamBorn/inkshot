local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipSender"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3318735829 or #src ~= 6181 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "EquipSender.Limits = table.freeze({\n\tRequestSaveLoadout = table.freeze({ Burst = 4, PerSecond = 1 }),\n\tRequestSelectLoadout = table.freeze({ Burst = 5, PerSecond = 2 }),\n\tRequestEquipLoadout = table.freeze({ Burst = 4, PerSecond = 1 }), -- (2026-10-14, Equip frame v2)\n})", "-- (2026-11-13, audit Modular client_ui_meta#35) the server's own limits: Shared.Networking.Remotes' RateLimit (one owner)\nlocal Remotes = require(game:GetService(\"ReplicatedStorage\").Shared.Networking.Remotes) :: any\nEquipSender.Limits = table.freeze({\n\tRequestSaveLoadout = Remotes.RequestSaveLoadout.RateLimit,\n\tRequestSelectLoadout = Remotes.RequestSelectLoadout.RateLimit,\n\tRequestEquipLoadout = Remotes.RequestEquipLoadout.RateLimit, -- (2026-10-14, Equip frame v2)\n})" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 496534481 or #src ~= 6384 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3318735829 -> 496534481 live=%d bytes=%d", PATH, sum(now), #now)
