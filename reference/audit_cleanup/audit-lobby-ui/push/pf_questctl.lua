local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.QuestController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1288602542 or #src ~= 14719 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local function onStep(dt: number)\n\tlocal banner = toast -- (2026-10-11, quest banner)\n\tif banner ~= nil then\n\t\tlocal ok, err = pcall(function()\n\t\t\tbanner:Step(toastClock or os.clock())\n\t\tend)\n", "-- (2026-11-13, round 4 perf, audit client_ui_meta#13) the banner's and the panel's steps are functions made once (they\n-- were two new closures every Heartbeat); each pcall still covers the same calls (the panel's arguments included)\nlocal function stepBanner(banner: any)\n\tbanner:Step(toastClock or os.clock())\nend\n\nlocal function stepPanel(current: any, dt: number)\n\tcurrent:Step(dt, serverNow(), isShowing())\nend\n\nlocal function onStep(dt: number)\n\tlocal banner = toast -- (2026-10-11, quest banner)\n\tif banner ~= nil then\n\t\tlocal ok, err = pcall(stepBanner, banner)\n" })
table.insert(H, { "\tlocal ok, err = pcall(function()\n\t\tcurrent:Step(dt, serverNow(), isShowing())\n\tend)\n", "\tlocal ok, err = pcall(stepPanel, current, dt)\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2901691687 or #src ~= 15060 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1288602542 -> 2901691687 live=%d bytes=%d", PATH, sum(now), #now)
