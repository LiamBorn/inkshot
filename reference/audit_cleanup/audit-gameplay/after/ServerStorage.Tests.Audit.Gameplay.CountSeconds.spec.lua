--!strict
--[[
	Audit/Gameplay/CountSeconds (audit 2026-11-13, Round 5, client_gameplay#46; reference/audit_cleanup/audit-gameplay/
	CHANGES.md "Round 5"): seconds instead of frames behind the switch CountSeconds (on CharacterVisualController.Puppet
	and on ProjectileRenderer.ShotVfx). Off (unset): a pose countdown moves one frame per frame and a carried trail is
	forgotten after 30 Steps, as before. On: a mid / far countdown moves the frame's time in 60ths of a second (a near
	puppet, interval 1, still every frame) and a trail is forgotten after 0.5 s.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Puppet = require(Client.Controllers.CharacterVisualController.Puppet) :: any
local ShotVfx = require(Client.Rendering.ProjectileRenderer.ShotVfx) :: any

return function(t: TestKit.Context)
	t.describe("Puppet pose countdown (client_gameplay#46)", function()
		t.it("off: one frame per frame at any frame rate", function()
			t.expect(Puppet._poseTick(4, 1 / 30, false)).toBe(1)
			t.expect(Puppet._poseTick(4, 1 / 144, false)).toBe(1)
			t.expect(Puppet._poseTick(1, 1 / 30, false)).toBe(1)
		end)

		t.it("on: 60ths of a second for an interval above 1, every frame near the camera", function()
			t.expect(math.abs(Puppet._poseTick(4, 1 / 30, true) - 2) < 1e-9).toBe(true)
			t.expect(math.abs(Puppet._poseTick(4, 1 / 144, true) - 60 / 144) < 1e-9).toBe(true)
			t.expect(Puppet._poseTick(1, 1 / 30, true)).toBe(1)
			t.expect(Puppet._poseTick(1, 1 / 144, true)).toBe(1)
		end)
	end)

	t.describe("ShotVfx carried trails (client_gameplay#46)", function()
		t.it("off: forgotten after 30 Steps, whatever the time", function()
			t.expect(ShotVfx._carrierForgotten(false, 130, 100, 9, 8.9)).toBe(false)
			t.expect(ShotVfx._carrierForgotten(false, 131, 100, 9, 8.9)).toBe(true)
		end)

		t.it("on: forgotten after 0.5 s of Step time, whatever the frame count", function()
			t.expect(ShotVfx._carrierForgotten(true, 500, 100, 10.4, 10)).toBe(false)
			t.expect(ShotVfx._carrierForgotten(true, 101, 100, 10.6, 10)).toBe(true)
			t.expect(ShotVfx._carrierForgotten(true, 999, 100, 10, nil)).toBe(false) -- no stamp yet: kept
		end)
	end)
end
