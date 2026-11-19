-- fps_polish stage 3 (2026-11-12): SquidEyeSpec, 2 hunk(s). Paste into execute_luau (Edit).
local SES = game:GetService("ScriptEditorService")
local m = game.ServerStorage.Tests.InputCamera["SquidEye.spec"]
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = m.Source
if #src == 10081 and sum(src) == 710193931 then return "SquidEyeSpec: already at 10081 / 710193931" end
if #src ~= 8975 or sum(src) ~= 3043667880 then return "STOP SquidEyeSpec: not what this build left: " .. #src .. " / " .. sum(src) end
local H = {
	{ [==[	* diving in: a quick plunge with a small dip under and back;
	* the swim's wider field of view holds across a gap, and is dropped for the kid;
]==], [==[	* diving in: a quick plunge with a small dip under and back;
	* (2026-11-12) turning into a squid on bare floor: the dry squid's height at once, no plunge;
	* the swim's wider field of view holds across a gap, and is dropped for the kid;
]==] },
	{ [==[

		t.it("diving in: a quick plunge with a small dip under and back", function()
]==], [==[

		-- (2026-11-12, on-screen pass) seen live: after every form change on bare floor the eye sank 0.66 studs under the
		-- dry squid's height and took a second to come back (the surface hold ran as if the squid had just left the ink)
		t.it("turning into a squid on bare floor: the eye stays at the dry squid's height (no plunge)", function()
			if not partOn() then
				return
			end
			for _, first in { "Kid", "" } do
				local state = FirstPerson.new()
				if first ~= "" then
					FirstPerson.stepHeight(state, DT, first)
				end
				local low, high = math.huge, -math.huge
				for _ = 1, 120 do
					local height = FirstPerson.stepHeight(state, DT, "Squid")
					low, high = math.min(low, height), math.max(high, height)
				end
				print(string.format("[SquidEye] a %s turning into a squid on bare floor: the eye %.3f .. %.3f (dry squid %.3f)", if first == "" then "fresh view" else "kid", low, high, DRY))
				t.expect(low).toBeCloseTo(DRY, 1e-4)
				t.expect(high).toBeCloseTo(DRY, 1e-4)
			end
		end)

		t.it("diving in: a quick plunge with a small dip under and back", function()
]==] },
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
