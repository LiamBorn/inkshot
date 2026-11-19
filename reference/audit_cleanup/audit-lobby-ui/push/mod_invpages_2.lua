local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenPages"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 984092272 or #src ~= 210100 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "InventoryScreenPages.UseGap = 1.05 -- s between USE calls from the 4th on (RequestUseItem: a burst of 3 at 1 / s)\n", "-- (2026-11-13, audit Modular client_ui_meta#35) RequestUseItem's own limit (Shared.Networking.Remotes): the first UseBurst\n-- calls go at once, then one each UseGap s (1 / PerSecond + 0.05: 1.05 s today, a burst of 3 at 1 / s)\nInventoryScreenPages.UseBurst = (require(ReplicatedStorage.Shared.Networking.Remotes) :: any).RequestUseItem.RateLimit.Burst\nInventoryScreenPages.UseGap = 1 / (require(ReplicatedStorage.Shared.Networking.Remotes) :: any).RequestUseItem.RateLimit.PerSecond + 0.05\n" })
table.insert(H, { "\t\t\t-- the next call: at once for the first three, then 1.05 s apart (the server's burst of 3 at 1 / s)\n\t\t\tlocal now = self._k.t\n\t\t\tuse.NextAt = if use.Sent >= 3 then math.max(now, use.LastAt + InventoryScreenPages.UseGap) else now", "\t\t\t-- the next call: at once for the first UseBurst, then UseGap s apart (the server's own limit, Remotes)\n\t\t\tlocal now = self._k.t\n\t\t\tuse.NextAt = if use.Sent >= InventoryScreenPages.UseBurst then math.max(now, use.LastAt + InventoryScreenPages.UseGap) else now" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3343920793 or #src ~= 210509 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 984092272 -> 3343920793 live=%d bytes=%d", PATH, sum(now), #now)
