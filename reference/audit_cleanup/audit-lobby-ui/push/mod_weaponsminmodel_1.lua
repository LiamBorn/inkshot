local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsMinModel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2955632480 or #src ~= 27001 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local LobbyController = script.Parent\nlocal WeaponsModel = require(LobbyController.WeaponsModel) :: any\nlocal LoadoutModel = require(LobbyController.LoadoutModel) :: any\n\nlocal WeaponsMinModel = {}", "local LobbyController = script.Parent\nlocal WeaponsModel = require(LobbyController.WeaponsModel) :: any\nlocal LoadoutModel = require(LobbyController.LoadoutModel) :: any\n-- (2026-11-13, audit Modular client_ui_lobby#46) the rules these texts tell, from their one owner\nlocal SpecialConfig = require(game:GetService(\"ReplicatedStorage\").Shared.Config.SpecialConfig) :: any\nlocal PassiveConfig = require(game:GetService(\"ReplicatedStorage\").Shared.Config.PassiveConfig) :: any\n\nlocal WeaponsMinModel = {}" })
table.insert(H, { "-- (W11) abilities lock 10 s after a use (SpecialConfig.Lock; today's card read the 5 s spawn lock)\nWeaponsMinModel.AbilityLock = \"10 s\"\n", "-- (W11) abilities lock 10 s after a use (SpecialConfig.Lock; today's card read the 5 s spawn lock); (2026-11-13, audit\n-- Modular client_ui_lobby#46) read from SpecialConfig.Lock: UseSeconds, else Seconds (as SpecialService)\nWeaponsMinModel.AbilityLock = tostring(if type(SpecialConfig.Lock.UseSeconds) == \"number\" then SpecialConfig.Lock.UseSeconds else SpecialConfig.Lock.Seconds) .. \" s\"\n" })
table.insert(H, { "\t\tout.Line = if owned then string.format(\"%d of 2 on %s they unlock with kills\", WeaponsMinModel.passiveCount(id, data), DOT)\n\t\t\telse \"Buy the \" .. name .. \" to unlock its passives\"\n\t\tif phone and owned then\n\t\t\tout.Line = string.format(\"%d of 2 on\", WeaponsMinModel.passiveCount(id, data))\n\t\tend", "\t\t-- (2026-11-13, audit Modular client_ui_lobby#46) how many can be on: PassiveConfig.Slots\n\t\tout.Line = if owned then string.format(\"%d of %d on %s they unlock with kills\", WeaponsMinModel.passiveCount(id, data), PassiveConfig.Slots, DOT)\n\t\t\telse \"Buy the \" .. name .. \" to unlock its passives\"\n\t\tif phone and owned then\n\t\t\tout.Line = string.format(\"%d of %d on\", WeaponsMinModel.passiveCount(id, data), PassiveConfig.Slots)\n\t\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1589986178 or #src ~= 27697 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2955632480 -> 1589986178 live=%d bytes=%d", PATH, sum(now), #now)
