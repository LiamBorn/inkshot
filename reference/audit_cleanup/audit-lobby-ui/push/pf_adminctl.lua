local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 930296612 or #src ~= 17122 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local function powersOn(): number\n\tlocal p = localPlayer()\n\tif p == nil then\n\t\treturn 0\n\tend\n\tlocal n = 0\n", "-- (2026-11-13, round 4 perf, audit client_ui_meta#13 / #28) the count depends only on the player's attributes: it is kept\n-- until one changes (AttributeChanged) instead of ~15 GetAttribute calls every Heartbeat\nlocal powersPlayer: Player? = nil\nlocal powersCount: number? = nil\nlocal function powersOn(): number\n\tlocal p = localPlayer()\n\tif p == nil then\n\t\treturn 0\n\tend\n\tif p ~= powersPlayer then\n\t\tpowersPlayer = p\n\t\tpowersCount = nil\n\t\tp.AttributeChanged:Connect(function()\n\t\t\tpowersCount = nil\n\t\tend)\n\tend\n\tif powersCount ~= nil then\n\t\treturn powersCount\n\tend\n\tlocal n = 0\n" })
table.insert(H, { "\tif p:GetAttribute(\"AdminWeapon\") ~= nil then\n\t\tn += 1\n\tend\n\treturn n\nend\n", "\tif p:GetAttribute(\"AdminWeapon\") ~= nil then\n\t\tn += 1\n\tend\n\tpowersCount = n\n\treturn n\nend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1607823742 or #src ~= 17612 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 930296612 -> 1607823742 live=%d bytes=%d", PATH, sum(now), #now)
