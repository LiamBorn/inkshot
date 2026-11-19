local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1998940116 or #src ~= 146966 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal guis: { [string]: ScreenGui } = {}\n\tfor _, name in order do\n\t\tlocal gui = tracker:Wait(name)\n", "\tlocal guis: { [string]: ScreenGui } = {}\n\tfor i, name in order do\n\t\t-- (audit 2026-11-14, round 6, client_ui_lobby#26) StartEarly (this ModuleScript's attribute; unset = the order\n\t\t-- above): the lobby starts once LobbyScreen is bound; the rest are waited for and bound behind it in their own\n\t\t-- thread, each one bound after the start through catchUp (the late-screen path), so a slow Weapons / shop / card\n\t\t-- / HUD bind no longer holds SPAWN and the keys. Without a LobbyScreen in time: the order above.\n\t\tif i == 2 and guis[order[1]] ~= nil and script:GetAttribute(\"StartEarly\") == true then\n\t\t\tlocal lobbyGui = guis[order[1]]\n\t\t\tbinders[order[1]](lobbyGui)\n\t\t\ttask.spawn(function()\n\t\t\t\tfor k = 2, #order do\n\t\t\t\t\tlocal rest = order[k]\n\t\t\t\t\tlocal restGui = tracker:Wait(rest)\n\t\t\t\t\tif restGui ~= nil then\n\t\t\t\t\t\tbinders[rest](restGui)\n\t\t\t\t\t\tif started then\n\t\t\t\t\t\t\tcatchUp(rest, restGui)\n\t\t\t\t\t\tend\n\t\t\t\t\tend\n\t\t\t\tend\n\t\t\t\tbindShowroomScreens(tracker, lobbyGui, binders) -- (weapon showroom)\n\t\t\t\tif started then\n\t\t\t\t\trefreshScreens()\n\t\t\t\t\trefreshDevice()\n\t\t\t\tend\n\t\t\t\ttracker:Watch()\n\t\t\t\tfor _, late in tracker:GetLate() do\n\t\t\t\t\tlog:Warn(\"%s is not bound yet (UiScreens is still binding); it binds when it appears\", late)\n\t\t\t\tend\n\t\t\t\tlog:Info(\"lobby screens bound behind the early start (StartEarly)\")\n\t\t\tend)\n\t\t\treturn\n\t\tend\n\t\tlocal gui = tracker:Wait(name)\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3045770531 or #src ~= 148224 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1998940116 -> 3045770531 live=%d bytes=%d", PATH, sum(now), #now)
