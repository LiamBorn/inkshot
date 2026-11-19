local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.HudEntry"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 4108808300 or #src ~= 11425 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "function HudEntry:KeyPressed()\n\tself.KeyAt = self.T\nend\n", "function HudEntry:KeyPressed()\n\tself.KeyAt = self.T\nend\n\n-- (2026-11-13, round 4 perf, audit client_ui_meta#28) the badge's and the row's parts, found once instead of every frame:\n-- a cached part that left its parent (or was never found) is looked up again, so a rebuilt badge is picked up as before\nlocal KIDS: { [Instance]: { [string]: Instance } } = setmetatable({}, { __mode = \"k\" }) :: any\nlocal function kid(parent: Instance, name: string): Instance?\n\tlocal byName = KIDS[parent]\n\tif byName == nil then\n\t\tbyName = {}\n\t\tKIDS[parent] = byName\n\tend\n\tlocal found = byName[name]\n\tif found == nil or found.Parent ~= parent then\n\t\tfound = parent:FindFirstChild(name)\n\t\tbyName[name] = found\n\tend\n\treturn found\nend\nlocal KID_CLASSES: { [Instance]: { [string]: Instance } } = setmetatable({}, { __mode = \"k\" }) :: any\nlocal function kidOfClass(parent: Instance, class: string): Instance?\n\tlocal byClass = KID_CLASSES[parent]\n\tif byClass == nil then\n\t\tbyClass = {}\n\t\tKID_CLASSES[parent] = byClass\n\tend\n\tlocal found = byClass[class]\n\tif found == nil or found.Parent ~= parent then\n\t\tfound = parent:FindFirstChildOfClass(class)\n\t\tbyClass[class] = found\n\tend\n\treturn found\nend\n" })
table.insert(H, { "\t\tlocal face = gear:FindFirstChild(\"Face\")\n", "\t\tlocal face = kid(gear, \"Face\")\n" })
table.insert(H, { "\t\tlocal art = badge:FindFirstChild(\"Art\")\n", "\t\tlocal art = kid(badge, \"Art\")\n" })
table.insert(H, { "\t\tlocal key = badge:FindFirstChild(\"KeyHint\")\n\t\tif key then\n\t\t\tkey.Visible = keyboard\n\t\t\tkey.TextTransparency = 1 - alpha\n\t\t\tlocal st = key:FindFirstChildOfClass(\"UIStroke\")\n", "\t\tlocal key = kid(badge, \"KeyHint\")\n\t\tif key then\n\t\t\tkey.Visible = keyboard\n\t\t\tkey.TextTransparency = 1 - alpha\n\t\t\tlocal st = kidOfClass(key, \"UIStroke\")\n" })
table.insert(H, { "\t\tlocal c = badge:FindFirstChild(\"Count\")\n\t\tif c then\n\t\t\tc.Visible = count > 0\n\t\t\tc.BackgroundTransparency = 1 - alpha\n\t\t\tlocal st = c:FindFirstChildOfClass(\"UIStroke\")\n", "\t\tlocal c = kid(badge, \"Count\")\n\t\tif c then\n\t\t\tc.Visible = count > 0\n\t\t\tc.BackgroundTransparency = 1 - alpha\n\t\t\tlocal st = kidOfClass(c, \"UIStroke\")\n" })
table.insert(H, { "\t\t\tlocal num = c:FindFirstChild(\"Number\")\n\t\t\tif num then\n\t\t\t\tnum.Text = tostring(count)\n", "\t\t\tlocal num = kid(c, \"Number\")\n\t\t\tif num then\n\t\t\t\t-- (2026-11-13, round 4 perf) the text only when the count (or the label: a rebuilt badge) changed; HudEntry is its only writer\n\t\t\t\tif self.NumShown ~= count or self.NumLabel ~= num then\n\t\t\t\t\tself.NumShown, self.NumLabel = count, num\n\t\t\t\t\tnum.Text = tostring(count)\n\t\t\t\tend\n" })
table.insert(H, { "\t\t\tlocal us = c:FindFirstChildOfClass(\"UIScale\")\n", "\t\t\tlocal us = kidOfClass(c, \"UIScale\")\n" })
table.insert(H, { "\t\tlocal cap = row:FindFirstChild(\"Keycap\")\n", "\t\tlocal cap = kid(row, \"Keycap\")\n" })
table.insert(H, { "\t\t\t\tlocal label = chip:FindFirstChild(\"Label\")\n", "\t\t\t\tlocal label = kid(chip, \"Label\")\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 167701241 or #src ~= 12686 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 4108808300 -> 167701241 live=%d bytes=%d", PATH, sum(now), #now)
