local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.StoreButtons"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1036978652 or #src ~= 30934 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tif priceBtn ~= nil then\n\t\tStoreButtons.Band(priceBtn, StoreButtons.ShinePeriod, 2)\n\tend\n\tshow(false)", "\t-- (2026-11-12, audit client_ui_lobby#46) kept: its endless sweep goes with Destroy\n\tlocal band: Frame? = nil\n\tif priceBtn ~= nil then\n\t\tband = StoreButtons.Band(priceBtn, StoreButtons.ShinePeriod, 2)\n\tend\n\tshow(false)" })
table.insert(H, { "\t\tfor _, connection in connections do\n\t\t\tconnection:Disconnect()\n\t\tend\n\t\ttable.clear(connections)\n\tend\n\n\treturn self\nend\n\nreturn StoreButtons", "\t\tfor _, connection in connections do\n\t\t\tconnection:Disconnect()\n\t\tend\n\t\ttable.clear(connections)\n\t\tif band ~= nil then\n\t\t\tband:Destroy() -- (audit client_ui_lobby#46) its RepeatCount -1 tween goes with it\n\t\t\tband = nil\n\t\tend\n\tend\n\n\treturn self\nend\n\nreturn StoreButtons" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3731087062 or #src ~= 31180 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1036978652 -> 3731087062 live=%d bytes=%d", PATH, sum(now), #now)
