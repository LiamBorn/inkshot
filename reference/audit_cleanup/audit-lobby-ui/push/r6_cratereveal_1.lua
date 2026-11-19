local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Crates.CrateReveal"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 135846816 or #src ~= 13561 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal lastFade = 1\n\tlocal lastScale = -1\n\tlocal card = {} :: Card\n", "\tlocal lastFade = 1\n\tlocal lastScale = -1\n\t-- (audit 2026-11-14, round 6, client_ui_meta#31) written only when they change (they were written every frame)\n\tlocal written: { Shown: boolean, Height: number?, Stroke: number } = { Shown = false, Height = nil, Stroke = 3 }\n\tlocal card = {} :: Card\n" })
table.insert(H, { "\t\tif not visible or scale <= 0 or fade <= 0 then\n\t\t\tgui.Enabled = false\n\t\t\treturn\n\t\tend\n\t\tgui.Enabled = true\n", "\t\tif not visible or scale <= 0 or fade <= 0 then\n\t\t\tif written.Shown then\n\t\t\t\twritten.Shown = false\n\t\t\t\tgui.Enabled = false\n\t\t\tend\n\t\t\treturn\n\t\tend\n\t\tif not written.Shown then\n\t\t\twritten.Shown = true\n\t\t\tgui.Enabled = true\n\t\tend\n" })
table.insert(H, { "\t\tgui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)\n", "\t\tif height ~= written.Height then\n\t\t\twritten.Height = height\n\t\t\tgui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)\n\t\tend\n" })
table.insert(H, { "\t\tif pixels > 0 then\n\t\t\tpanelStroke.Thickness = math.max(1, pixels * 8 / 700)\n\t\tend\n", "\t\tif pixels > 0 then\n\t\t\tlocal stroke = math.max(1, pixels * 8 / 700)\n\t\t\tif stroke ~= written.Stroke then\n\t\t\t\twritten.Stroke = stroke\n\t\t\t\tpanelStroke.Thickness = stroke\n\t\t\tend\n\t\tend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1710210953 or #src ~= 14072 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 135846816 -> 1710210953 live=%d bytes=%d", PATH, sum(now), #now)
