local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 625826131 or #src ~= 69531 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "-- (pages build) s between RequestMarkSeen sends (its rate limit: 4 at once, then 1 a second)\nInventoryController.MarkGap = 1.05", "-- (pages build) s between RequestMarkSeen sends (its rate limit: 4 at once, then 1 a second); (2026-11-13, audit Modular\n-- client_ui_meta#35) from that limit in Shared.Networking.Remotes: 1 / PerSecond + 0.05 (1.05 s today)\nInventoryController.MarkGap = 1 / (require(ReplicatedStorage.Shared.Networking.Remotes) :: any).RequestMarkSeen.RateLimit.PerSecond + 0.05" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1686231608 or #src ~= 69767 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 625826131 -> 1686231608 live=%d bytes=%d", PATH, sum(now), #now)
