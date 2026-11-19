local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Scene"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1720185867 or #src ~= 11185 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "function Scene.restorePlan(snapshot: Snapshot, preset: Preset, current: { [string]: any }): { [string]: any }\n\tlocal plan: { [string]: any } = {}\n\tfor key, value in snapshot do\n\t\tif current[key] == preset[key] then\n\t\t\tplan[key] = value\n\t\tend\n\tend\n\treturn plan\nend", "function Scene.restorePlan(snapshot: Snapshot, preset: Preset, current: { [string]: any }): { [string]: any }\n\t-- (2026-11-12, audit client_ui_lobby#28) numbers and colours within Scene.Tolerance (Lighting stores float32; the\n\t-- Range.Scene copy compares the same way)\n\tlocal function same(a: any, b: any): boolean\n\t\tif type(a) == \"number\" and type(b) == \"number\" then\n\t\t\treturn math.abs(a - b) <= Scene.Tolerance * math.max(1, math.abs(b))\n\t\telseif typeof(a) == \"Color3\" and typeof(b) == \"Color3\" then\n\t\t\treturn math.abs(a.R - b.R) <= Scene.Tolerance and math.abs(a.G - b.G) <= Scene.Tolerance and math.abs(a.B - b.B) <= Scene.Tolerance\n\t\tend\n\t\treturn a == b\n\tend\n\tlocal plan: { [string]: any } = {}\n\tfor key, value in snapshot do\n\t\tif same(current[key], preset[key]) then\n\t\t\tplan[key] = value\n\t\tend\n\tend\n\treturn plan\nend" })
table.insert(H, { "Scene.AimMargin = 1 -- studs the aim point stays inside the back wall's border", "Scene.AimMargin = 1 -- studs the aim point stays inside the back wall's border\nScene.Tolerance = 1e-4 -- (audit client_ui_lobby#28) restorePlan's float32 compare (as Range.Scene)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3039378933 or #src ~= 11845 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1720185867 -> 3039378933 live=%d bytes=%d", PATH, sum(now), #now)
