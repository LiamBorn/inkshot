-- fps_polish stage 4 (2026-11-12, the carry's grace): ViewFeelConfig, 1 hunk(s). Paste into execute_luau (Edit).
local SES = game:GetService("ScriptEditorService")
local m = game.ReplicatedStorage.Shared.Config.ViewFeelConfig
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = m.Source
if #src == 7369 and sum(src) == 3048197035 then return "ViewFeelConfig: already at 7369 / 3048197035" end
if #src ~= 7233 or sum(src) ~= 4077150061 then return "STOP ViewFeelConfig: not what this build left: " .. #src .. " / " .. sum(src) end
local H = {
	{ "\t\tFrom = 0.62, -- share of the run's top speed where it may start ...\n\t\tLeave = 0.45, -- ... and under which it ends\n\t\tDelay = 0.28, -- s at that speed before it starts (a short strafe never drops the gun)\n", "\t\tFrom = 0.62, -- share of the run's top speed where it may start ...\n\t\tLeave = 0.45, -- ... and under which it ends ...\n\t\tGrace = 0.1, -- ... once it has stayed under for this long (s): the body's speed dips for a frame on seams and steps (2026-11-12)\n\t\tDelay = 0.28, -- s at that speed before it starts (a short strafe never drops the gun)\n" },
}
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	if a == nil or string.find(src, h[1], b + 1, true) ~= nil then return "STOP ViewFeelConfig: hunk " .. i .. " is not there exactly once" end
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if #src ~= 7369 or sum(src) ~= 3048197035 then return "STOP ViewFeelConfig: result would be " .. #src .. " / " .. sum(src) end
local f, err = loadstring(src)
if f == nil then return "STOP ViewFeelConfig: compile " .. tostring(err) end
SES:UpdateSourceAsync(m, function() return src end)
local now = m.Source
return "ViewFeelConfig " .. #now .. " / " .. sum(now)
