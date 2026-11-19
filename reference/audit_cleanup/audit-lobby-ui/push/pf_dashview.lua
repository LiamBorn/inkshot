local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashView"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2901984627 or #src ~= 55415 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "function DashView:_stepRail(t: number, dt: number, amt: number)\n", "-- (2026-11-13, round 4 perf, audit client_ui_meta#28) a frame's text labels / images / icon frames, collected once and\n-- again only after a descendant was added or removed (GetDescendants every frame before); the writes are the same\nlocal function partsOf(holder: any, key: string, root: Instance): any\n\tlocal parts = holder[key]\n\tif parts == nil or parts.Root ~= root then\n\t\tif parts ~= nil then\n\t\t\tparts.Added:Disconnect()\n\t\t\tparts.Removing:Disconnect()\n\t\tend\n\t\tlocal fresh: any = { Root = root, Dirty = true, Labels = {}, Images = {}, Caps = {}, Icons = {} }\n\t\tfresh.Added = root.DescendantAdded:Connect(function()\n\t\t\tfresh.Dirty = true\n\t\tend)\n\t\tfresh.Removing = root.DescendantRemoving:Connect(function()\n\t\t\tfresh.Dirty = true\n\t\tend)\n\t\tholder[key] = fresh\n\t\tparts = fresh\n\tend\n\tif parts.Dirty then\n\t\tparts.Dirty = false\n\t\ttable.clear(parts.Labels)\n\t\ttable.clear(parts.Images)\n\t\ttable.clear(parts.Caps)\n\t\ttable.clear(parts.Icons)\n\t\tfor _, d in root:GetDescendants() do\n\t\t\tif d:IsA(\"TextLabel\") then\n\t\t\t\ttable.insert(parts.Labels, d)\n\t\t\telseif d:IsA(\"ImageLabel\") then\n\t\t\t\ttable.insert(parts.Images, d)\n\t\t\telseif d:IsA(\"Frame\") then\n\t\t\t\tif d.Name == \"Keycap\" then\n\t\t\t\t\ttable.insert(parts.Caps, d)\n\t\t\t\telseif d.Name == \"Icon\" then\n\t\t\t\t\ttable.insert(parts.Icons, d)\n\t\t\t\tend\n\t\t\tend\n\t\tend\n\tend\n\treturn parts\nend\n\nfunction DashView:_stepRail(t: number, dt: number, amt: number)\n" })
table.insert(H, { "\t\tfor _, d in close:GetDescendants() do\n\t\t\tif d:IsA(\"TextLabel\") then\n\t\t\t\td.TextTransparency = 1 - a\n\t\t\telseif d.Name == \"Keycap\" and d:IsA(\"Frame\") then\n\t\t\t\td.BackgroundTransparency = 1 - a\n\t\t\tend\n\t\tend\n", "\t\tlocal parts = partsOf(self, \"CloseParts\", close) -- (2026-11-13, round 4 perf, audit client_ui_meta#28)\n\t\tfor _, d in parts.Labels do\n\t\t\td.TextTransparency = 1 - a\n\t\tend\n\t\tfor _, d in parts.Caps do\n\t\t\td.BackgroundTransparency = 1 - a\n\t\tend\n" })
table.insert(H, { "\t\tfor _, d in toast.Frame:GetDescendants() do\n\t\t\tif d:IsA(\"TextLabel\") then\n\t\t\t\td.TextTransparency = 1 - a\n\t\t\telseif d:IsA(\"ImageLabel\") then\n\t\t\t\td.ImageTransparency = 1 - a\n\t\t\telseif d.Name == \"Icon\" and d:IsA(\"Frame\") then\n\t\t\t\td.BackgroundTransparency = 1 - a\n\t\t\tend\n\t\tend\n", "\t\tlocal parts = partsOf(toast, \"Parts\", toast.Frame) -- (2026-11-13, round 4 perf, audit client_ui_meta#28)\n\t\tfor _, d in parts.Labels do\n\t\t\td.TextTransparency = 1 - a\n\t\tend\n\t\tfor _, d in parts.Images do\n\t\t\td.ImageTransparency = 1 - a\n\t\tend\n\t\tfor _, d in parts.Icons do\n\t\t\td.BackgroundTransparency = 1 - a\n\t\tend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2351779021 or #src ~= 56803 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2901984627 -> 2351779021 live=%d bytes=%d", PATH, sum(now), #now)
