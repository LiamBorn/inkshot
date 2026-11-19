local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopInk"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1046524508 or #src ~= 72553 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tEnds: number,\n\tDryAt: number?,\n\tDryRate: number?,\n}\n", "\tEnds: number,\n\tDryAt: number?,\n\tDryRate: number?,\n\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) its frame's Visible and Rotation as last written: _stepDrops\n\t-- writes those two only when they change\n\tShown: boolean?,\n\tTurn: number?,\n}\n" })
table.insert(H, { "\t\t\tEnds = start + InkSplat.dropEnd(drop, options) / rate,\n\t\t\tDryAt = nil,\n\t\t\tDryRate = nil,\n\t\t})\n", "\t\t\tEnds = start + InkSplat.dropEnd(drop, options) / rate,\n\t\t\tDryAt = nil,\n\t\t\tDryRate = nil,\n\t\t\tShown = false, -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) as written above (a pooled frame's Rotation: unknown)\n\t\t})\n" })
table.insert(H, { "\t\tif at == nil then\n\t\t\tframe.Visible = false\n\t\t\tcontinue\n\t\tend\n", "\t\tif at == nil then\n\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) Visible / Rotation only when they change: nothing but ShopInk\n\t\t\t-- writes a droplet frame's Visible or Rotation (made and pooled here; the binder's fader skips the FlyLayer)\n\t\t\tif droplet.Shown ~= false then\n\t\t\t\tframe.Visible = false\n\t\t\t\tdroplet.Shown = false\n\t\t\tend\n\t\t\tcontinue\n\t\tend\n" })
table.insert(H, { "\t\tframe.Rotation = at.Rotation\n\t\tframe.BackgroundTransparency = 1 - alpha\n\t\tframe.Visible = true\n", "\t\tif droplet.Turn ~= at.Rotation then -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) when it changes\n\t\t\tframe.Rotation = at.Rotation\n\t\t\tdroplet.Turn = at.Rotation\n\t\tend\n\t\tframe.BackgroundTransparency = 1 - alpha\n\t\tif droplet.Shown ~= true then\n\t\t\tframe.Visible = true\n\t\t\tdroplet.Shown = true\n\t\tend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1626869771 or #src ~= 73388 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1046524508 -> 1626869771 live=%d bytes=%d", PATH, sum(now), #now)
