--!strict
--[[
	Audit/Gameplay/FireFollowsTier (audit 2026-11-13, Round 5, client_gameplay#21; reference/audit_cleanup/audit-gameplay/
	CHANGES.md "Round 5"): the fireball's fire, smoke, sparks and light and a rocket's flame, smoke and glow follow the
	quality tier like the blast's ink while the switch FireFollowsTier on ProjectileRenderer is on. Off (unset): no
	tier numbers, so the counts are today's (22 / 14 / 26) at any distance. On: ShotVfxConfig.Quality's CountScale and
	MaxDistance for the tier the shot VFX use.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig) :: any

local ProjectileRenderer = require(StarterPlayer.StarterPlayerScripts.Client.Rendering.ProjectileRenderer) :: any

return function(t: TestKit.Context)
	t.describe("ProjectileRenderer: fireball and rocket effects by tier (client_gameplay#21)", function()
		t.it("off: no tier numbers and the counts as they are", function()
			t.expect(ProjectileRenderer._fireTierFor(false, "Low")).toBeNil()
			t.expect(ProjectileRenderer._fireTierFor(false, "High")).toBeNil()
			t.expect(ProjectileRenderer._fireScaled(22, 1)).toBe(22)
			t.expect(ProjectileRenderer._fireScaled(14, 1)).toBe(14)
			t.expect(ProjectileRenderer._fireScaled(26, 1)).toBe(26)
		end)

		t.it("on: the tier's count scale and distance; an unknown tier is Medium", function()
			for _, tier in { "Low", "Medium", "High" } do
				local spec = ProjectileRenderer._fireTierFor(true, tier)
				t.expect(spec.CountScale).toBe(ShotVfxConfig.Quality[tier].CountScale)
				t.expect(spec.MaxDistance).toBe(ShotVfxConfig.Quality[tier].MaxDistance)
			end
			t.expect(ProjectileRenderer._fireTierFor(true, "Ultra").CountScale).toBe(ShotVfxConfig.Quality.Medium.CountScale)
		end)

		t.it("scales a count, keeping at least one particle", function()
			t.expect(ProjectileRenderer._fireScaled(22, 0.5)).toBe(11)
			t.expect(ProjectileRenderer._fireScaled(14, 0.75)).toBe(11)
			t.expect(ProjectileRenderer._fireScaled(26, 0.5)).toBe(13)
			t.expect(ProjectileRenderer._fireScaled(1, 0.1)).toBe(1)
		end)
	end)
end
