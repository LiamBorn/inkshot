-- fps_polish stage 4 (2026-11-12, the carry's grace): ViewFeelSpec, 3 hunk(s). Paste into execute_luau (Edit).
local SES = game:GetService("ScriptEditorService")
local m = game.ServerStorage.Tests.InputCamera["ViewFeel.spec"]
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = m.Source
if #src == 28745 and sum(src) == 1296434592 then return "ViewFeelSpec: already at 28745 / 1296434592" end
if #src ~= 27086 or sum(src) ~= 4065805203 then return "STOP ViewFeelSpec: not what this build left: " .. #src .. " / " .. sum(src) end
local H = {
	{ "\t\t\tend\n\t\t\t-- slowing under Leave of the top speed ends it within 0.15 s\n\t\t\tlocal slow = ViewFeel.new()\n", "\t\t\tend\n\t\t\t-- slowing under Leave of the top speed ends it within 0.15 s of the Grace (2026-11-12)\n\t\t\tlocal slow = ViewFeel.new()\n" },
	{ "\t\t\tsteps(slow, running, 1.5)\n\t\t\tsteps(slow, input({ Velocity = RUNNING * (CARRY.Leave - 0.05) }), 0.15)\n\t\t\tt.expect(slow.Run).toBeLessThan(0.05)\n", "\t\t\tsteps(slow, running, 1.5)\n\t\t\tsteps(slow, input({ Velocity = RUNNING * (CARRY.Leave - 0.05) }), (CARRY.Grace or 0) + 0.15)\n\t\t\tt.expect(slow.Run).toBeLessThan(0.05)\n" },
	{ "\t\t\tt.expect(between.Run).toBe(0)\n\t\tend)\n", "\t\t\tt.expect(between.Run).toBe(0)\n\t\tend)\n\n\t\t-- (2026-11-12, live pass) the root's own velocity dips for a frame or two on seams and steps while the run goes on:\n\t\t-- each dip used to drop the gun out of the carry for half a second\n\t\tt.it(\"a dip of the body's speed for a frame or two does not drop the carry; a slow-down that lasts does\", function()\n\t\t\tif not ViewFeel.part(\"Carry\") then\n\t\t\t\treturn\n\t\t\tend\n\t\t\tlocal running = input({ Velocity = RUNNING })\n\t\t\tlocal dip = input({ Velocity = RUNNING * 0.25 })\n\t\t\tlocal state = ViewFeel.new()\n\t\t\tsteps(state, running, 1.5)\n\t\t\tt.expect(state.Run).toBeGreaterThan(0.99)\n\t\t\tlocal lowest = 1\n\t\t\tlocal function note()\n\t\t\t\tlowest = math.min(lowest, state.Run)\n\t\t\tend\n\t\t\tfor _ = 1, 12 do -- dips of 1, 2 and 3 frames a quarter second apart, as the live pass saw them\n\t\t\t\tfor frames = 1, 3 do\n\t\t\t\t\tsteps(state, dip, frames / 60, note)\n\t\t\t\t\tsteps(state, running, 0.25, note)\n\t\t\t\tend\n\t\t\tend\n\t\t\tprint(string.format(\"[ViewFeel] 36 dips of 1 to 3 frames in a run: the carry never under %.3f\", lowest))\n\t\t\tt.expect(lowest).toBeGreaterThan(0.99)\n\t\t\t-- a dip does not restart the delay before the carry either\n\t\t\tlocal entering = ViewFeel.new()\n\t\t\tsteps(entering, running, CARRY.Delay * 0.5)\n\t\t\tsteps(entering, dip, 2 / 60)\n\t\t\tsteps(entering, running, CARRY.Delay * 0.5 + 0.25)\n\t\t\tt.expect(entering.Run).toBeGreaterThan(0.7)\n\t\t\t-- a real slow-down: nothing for Grace, then up as fast as before\n\t\t\tlocal slow = ViewFeel.new()\n\t\t\tsteps(slow, running, 1.5)\n\t\t\tsteps(slow, dip, CARRY.Grace - 1 / 60)\n\t\t\tt.expect(slow.Run).toBeGreaterThan(0.99)\n\t\t\tsteps(slow, dip, 0.15 + 1 / 60)\n\t\t\tt.expect(slow.Run).toBeLessThan(0.05)\n\t\tend)\n" },
}
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	if a == nil or string.find(src, h[1], b + 1, true) ~= nil then return "STOP ViewFeelSpec: hunk " .. i .. " is not there exactly once" end
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if #src ~= 28745 or sum(src) ~= 1296434592 then return "STOP ViewFeelSpec: result would be " .. #src .. " / " .. sum(src) end
local f, err = loadstring(src)
if f == nil then return "STOP ViewFeelSpec: compile " .. tostring(err) end
SES:UpdateSourceAsync(m, function() return src end)
local now = m.Source
return "ViewFeelSpec " .. #now .. " / " .. sum(now)
