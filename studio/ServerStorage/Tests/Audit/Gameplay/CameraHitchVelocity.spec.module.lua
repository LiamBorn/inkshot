--!strict
--[[
	Audit/Gameplay/CameraHitchVelocity (audit 2026-11-13, Round 4, cg#50; reference/audit_cleanup/audit-gameplay/CHANGES.md
	"Round 4"): an anchored (scripted) subject's velocity from two feet positions. Switch off (unset, today's): over the
	clamped step, so a hitch longer than FOLLOW.MaxFrameDt reads too fast; switch on (the CameraController attribute
	RawFrameVelocity): over the raw frame time. A normal frame reads the same either way.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local CameraController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	t.describe("CameraController._kinematicVelocity (cg#50)", function()
		local before, after = Vector3.new(0, 0, 0), Vector3.new(0, 0, 50) -- 50 studs during a 0.5 s hitch, step clamped to 0.1

		t.it("keeps today's divide by the clamped step while the switch is off", function()
			local v = CameraController._kinematicVelocity
			t.expect(v(before, after, 0.1, 0.5, false)).toBeCloseTo(Vector3.new(0, 0, 500), 1e-6)
			t.expect(v(nil, after, 0.1, 0.5, false)).toBe(Vector3.zero)
			t.expect(v(before, after, 0, 0.5, false)).toBe(Vector3.zero)
		end)

		t.it("divides by the raw frame time with the switch on", function()
			local v = CameraController._kinematicVelocity
			t.expect(v(before, after, 0.1, 0.5, true)).toBeCloseTo(Vector3.new(0, 0, 100), 1e-6)
			t.expect(v(before, after, 0.1, nil, true)).toBeCloseTo(Vector3.new(0, 0, 500), 1e-6) -- no frame time: the step
			local step = Vector3.new(0, 0, 1)
			t.expect(v(before, step, 1 / 60, 1 / 60, true)).toBeCloseTo(v(before, step, 1 / 60, 1 / 60, false), 1e-9)
		end)
	end)
end
