local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1081294904 or #src ~= 45447 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local function settingNumber(name: string, fallback: number): number\n\tlocal ok, value = pcall(function(): any\n\t\treturn SettingsController:GetValue(name)\n\tend)\n\treturn if ok and type(value) == \"number\" and value == value then value else fallback\nend\n", "-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the same read in the same pcall, made once instead of as a new\n-- closure on every call (the room's step reads two settings a frame)\nlocal function readSetting(name: string): any\n\treturn SettingsController:GetValue(name)\nend\n\nlocal function settingNumber(name: string, fallback: number): number\n\tlocal ok, value = pcall(readSetting, name)\n\treturn if ok and type(value) == \"number\" and value == value then value else fallback\nend\n" })
table.insert(H, { "\tlocal emergencyClose: () -> ()\n\n\tlocal function stepRoom(dt: number)\n\t\tlocal current = frames\n\t\tif current == nil then\n\t\t\treturn\n\t\tend\n\t\tif viewWasActive and deps.View ~= nil then\n\t\t\tlocal ok, active = pcall(function(): boolean\n\t\t\t\treturn deps.View:IsActive() == true\n\t\t\tend)\n", "\tlocal emergencyClose: () -> ()\n\n\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) the lobby-view check made once (a new closure every frame\n\t-- before); the same call in the same pcall\n\tlocal function viewActive(): boolean\n\t\treturn deps.View:IsActive() == true\n\tend\n\n\tlocal function stepRoom(dt: number)\n\t\tlocal current = frames\n\t\tif current == nil then\n\t\t\treturn\n\t\tend\n\t\tif viewWasActive and deps.View ~= nil then\n\t\t\tlocal ok, active = pcall(viewActive)\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1977451496 or #src ~= 45869 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1081294904 -> 1977451496 live=%d bytes=%d", PATH, sum(now), #now)
