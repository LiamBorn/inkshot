local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2104072318 or #src ~= 160743 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tself._shown = true\n\tself._phase = \"waiting\"\n", "\tself._shown = true\n\tself._shows = (self._shows or 0) + 1 -- (2026-11-13, audit client_ui_meta#37) which show a BACK close belongs to\n\tself._phase = \"waiting\"\n" })
table.insert(H, { "\t\tself:_after(Missions.CloseDelay, function()\n\t\t\tif self._shown and self._phase ~= \"closing\" then\n", "\t\t-- (2026-11-13, audit client_ui_meta#37) only this show's close: a hide before it runs leaves the job behind\n\t\t-- (Step doesn't run hidden), and it must not close the next show\n\t\tlocal show = self._shows\n\t\tself:_after(Missions.CloseDelay, function()\n\t\t\tif self._shown and self._shows == show and self._phase ~= \"closing\" then\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2857012143 or #src ~= 161087 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2104072318 -> 2857012143 live=%d bytes=%d", PATH, sum(now), #now)
