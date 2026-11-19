-- fps_polish stage 3 (2026-11-12): FirstPerson, 1 hunk(s). Paste into execute_luau (Edit).
local SES = game:GetService("ScriptEditorService")
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.FirstPerson
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = m.Source
if #src == 20831 and sum(src) == 3102776287 then return "FirstPerson: already at 20831 / 3102776287" end
if #src ~= 20551 or sum(src) ~= 220274304 then return "STOP FirstPerson: not what this build left: " .. #src .. " / " .. sum(src) end
local H = {
	{ "\tthen\n\t\tstate.Height, state.HeightV, state.Surface = target, 0, 0\n\t\treturn target\n", "\tthen\n\t\t-- (2026-11-12, on-screen pass) a squid that starts out of the ink has not just left it: no surface hold for it (the\n\t\t-- hold sank the eye 0.66 studs under the dry squid's height for a second after every form change on bare floor)\n\t\tstate.Height, state.HeightV, state.Surface = target, 0, if profile == \"Submerged\" then 0 else math.huge\n\t\treturn target\n" },
}
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	if a == nil or string.find(src, h[1], b + 1, true) ~= nil then return "STOP FirstPerson: hunk " .. i .. " is not there exactly once" end
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if #src ~= 20831 or sum(src) ~= 3102776287 then return "STOP FirstPerson: result would be " .. #src .. " / " .. sum(src) end
local f, err = loadstring(src)
if f == nil then return "STOP FirstPerson: compile " .. tostring(err) end
SES:UpdateSourceAsync(m, function() return src end)
local now = m.Source
return "FirstPerson " .. #now .. " / " .. sum(now)
