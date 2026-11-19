-- fps_polish stage 3 (2026-11-12): SquidEyeSpec, 2 hunk(s). Paste into execute_luau (Edit).
local SES = game:GetService("ScriptEditorService")
local m = game.ServerStorage.Tests.InputCamera["SquidEye.spec"]
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = m.Source
if #src == 10081 and sum(src) == 710193931 then return "SquidEyeSpec: already at 10081 / 710193931" end
if #src ~= 8975 or sum(src) ~= 3043667880 then return "STOP SquidEyeSpec: not what this build left: " .. #src .. " / " .. sum(src) end
local H = {
	{ "\t* diving in: a quick plunge with a small dip under and back;\n\t* the swim's wider field of view holds across a gap, and is dropped for the kid;\n", "\t* diving in: a quick plunge with a small dip under and back;\n\t* (2026-11-12) turning into a squid on bare floor: the dry squid's height at once, no plunge;\n\t* the swim's wider field of view holds across a gap, and is dropped for the kid;\n" },
	{ "\n\t\tt.it(\"diving in: a quick plunge with a small dip under and back\", function()\n", "\n\t\t-- (2026-11-12, on-screen pass) seen live: after every form change on bare floor the eye sank 0.66 studs under the\n\t\t-- dry squid's height and took a second to come back (the surface hold ran as if the squid had just left the ink)\n\t\tt.it(\"turning into a squid on bare floor: the eye stays at the dry squid's height (no plunge)\", function()\n\t\t\tif not partOn() then\n\t\t\t\treturn\n\t\t\tend\n\t\t\tfor _, first in { \"Kid\", \"\" } do\n\t\t\t\tlocal state = FirstPerson.new()\n\t\t\t\tif first ~= \"\" then\n\t\t\t\t\tFirstPerson.stepHeight(state, DT, first)\n\t\t\t\tend\n\t\t\t\tlocal low, high = math.huge, -math.huge\n\t\t\t\tfor _ = 1, 120 do\n\t\t\t\t\tlocal height = FirstPerson.stepHeight(state, DT, \"Squid\")\n\t\t\t\t\tlow, high = math.min(low, height), math.max(high, height)\n\t\t\t\tend\n\t\t\t\tprint(string.format(\"[SquidEye] a %s turning into a squid on bare floor: the eye %.3f .. %.3f (dry squid %.3f)\", if first == \"\" then \"fresh view\" else \"kid\", low, high, DRY))\n\t\t\t\tt.expect(low).toBeCloseTo(DRY, 1e-4)\n\t\t\t\tt.expect(high).toBeCloseTo(DRY, 1e-4)\n\t\t\tend\n\t\tend)\n\n\t\tt.it(\"diving in: a quick plunge with a small dip under and back\", function()\n" },
}
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	if a == nil or string.find(src, h[1], b + 1, true) ~= nil then return "STOP SquidEyeSpec: hunk " .. i .. " is not there exactly once" end
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if #src ~= 10081 or sum(src) ~= 710193931 then return "STOP SquidEyeSpec: result would be " .. #src .. " / " .. sum(src) end
local f, err = loadstring(src)
if f == nil then return "STOP SquidEyeSpec: compile " .. tostring(err) end
SES:UpdateSourceAsync(m, function() return src end)
local now = m.Source
return "SquidEyeSpec " .. #now .. " / " .. sum(now)
