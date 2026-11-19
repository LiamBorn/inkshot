local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1100401365 or #src ~= 30612 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" })
table.insert(H, { "\tRunService.RenderStepped:Connect(function()\n\t\tif not enabled() then return end\n", "\tRunService.RenderStepped:Connect(PerfProbe.Wrap(\"PartyController\", function()\n\t\tif not enabled() then return end\n" })
table.insert(H, { "\t\tstepToast()\n\tend)\n", "\t\tstepToast()\n\tend))\n" })
table.insert(H, { "\t\t\t\tlocal okF, isFriend = pcall(function() return player:IsFriendsWith(p.UserId) end)\n", "\t\t\t\t-- (2026-11-13, round 4: audit-server's Low) IsFriendsWithAsync, the current name; the deprecated one only if it fails\n\t\t\t\tlocal okF, isFriend = pcall(function() return (player :: any):IsFriendsWithAsync(p.UserId) end)\n\t\t\t\tif not okF then\n\t\t\t\t\tokF, isFriend = pcall(function() return player:IsFriendsWith(p.UserId) end)\n\t\t\t\tend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2612422567 or #src ~= 31050 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1100401365 -> 2612422567 live=%d bytes=%d", PATH, sum(now), #now)
