local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenFinal"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 692775009 or #src ~= 150318 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal wireCard: (c: Card) -> ()\n", "\tlocal wireCard: (c: Card) -> ()\n\tlocal dropCard: (key: string, c: Card) -> () -- (audit client_ui_lobby#24) defined with wireCard\n" })
table.insert(H, { "\t\tfor _, c in cards do\n\t\t\tif not keep[c] then\n\t\t\t\tc.Frame.Parent = nil\n\t\t\tend\n\t\tend\n\t\tcards = newCards", "\t\tfor _, c in cards do\n\t\t\tif not keep[c] then\n\t\t\t\tc.Frame.Parent = nil\n\t\t\tend\n\t\tend\n\t\t-- (2026-11-12, audit client_ui_lobby#24) skin cards no longer in the grid go (opening SKINS on 20 guns used to\n\t\t-- keep ~200 hidden cards, each with its own 3-D picture, until Destroy); gun cards stay cached as before\n\t\tfor key, c in cardCache do\n\t\t\tif not keep[c] and string.sub(key, 1, 5) == \"skin:\" then\n\t\t\t\tdropCard(key, c)\n\t\t\tend\n\t\tend\n\t\tcards = newCards" })
table.insert(H, { "\twireCard = function(c: Card)\n\t\tif c.Wired then\n\t\t\treturn\n\t\tend\n\t\tc.Wired = true\n\t\twire(c.Frame, function()", "\t-- (2026-11-12, audit client_ui_lobby#24) a dropped card: its wire's connections, its 3-D picture and its frame\n\tdropCard = function(key: string, c: Card)\n\t\tcardCache[key] = nil\n\t\tlocal w = c.Wire\n\t\tif w ~= nil then\n\t\t\tfor _, conn in w.Connections do\n\t\t\t\tconn:Disconnect()\n\t\t\tend\n\t\t\tlocal at = table.find(wires, w)\n\t\t\tif at ~= nil then\n\t\t\t\ttable.remove(wires, at)\n\t\t\tend\n\t\tend\n\t\tif c.Picture ~= nil then\n\t\t\tsafe(function()\n\t\t\t\tc.Picture:Destroy()\n\t\t\tend)\n\t\tend\n\t\tc.Frame:Destroy()\n\tend\n\twireCard = function(c: Card)\n\t\tif c.Wired then\n\t\t\treturn\n\t\tend\n\t\tc.Wired = true\n\t\tc.Wire = wire(c.Frame, function()" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1846394097 or #src ~= 151257 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 692775009 -> 1846394097 live=%d bytes=%d", PATH, sum(now), #now)
