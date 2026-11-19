--!strict
-- (2026-10-11, user request: "fade the shot trail's near end in first person") ShotVfx.nearReveal + the Trail Near*
-- numbers: the shooter's own round leaving right by the camera (first person) draws nothing until NearStart studs
-- out, then its head fades in over NearFade studs; a third-person camera is never near enough to change anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ShotVfx = require(StarterPlayer.StarterPlayerScripts.Client.Rendering.ProjectileRenderer.ShotVfx)

local TRAIL = ShotVfxConfig.Trail

return function(t: TestKit.Context)
	t.describe("Trail near fade", function()
		t.it("hides the round nearer than NearStart, fades its head in over NearFade, then draws it as usual", function()
			local shown, transparency = ShotVfx.nearReveal(0)
			t.expect(shown).toBe(false)
			t.expect(transparency).toBe(1)
			shown = ShotVfx.nearReveal(TRAIL.NearStart - 0.01)
			t.expect(shown).toBe(false)
			shown, transparency = ShotVfx.nearReveal(TRAIL.NearStart)
			t.expect(shown).toBe(true)
			t.expect(transparency).toBeCloseTo(1, 1e-6)
			shown, transparency = ShotVfx.nearReveal(TRAIL.NearStart + TRAIL.NearFade / 2)
			t.expect(shown).toBe(true)
			t.expect(transparency).toBeCloseTo(0.5, 1e-6)
			shown, transparency = ShotVfx.nearReveal(TRAIL.NearStart + TRAIL.NearFade + 5)
			t.expect(shown).toBe(true)
			t.expect(transparency).toBe(0)
			t.expect((ShotVfx.nearReveal(0 / 0))).toBe(false) -- NaN never draws
		end)

		t.it("reaches past the first-person muzzle but never a third-person camera", function()
			-- first person: the gameplay muzzle (chest + right + forward, WeaponConfig) is a few studs from the eye
			t.expect(TRAIL.NearSpawn).toBeGreaterThan(4)
			t.expect(TRAIL.NearStart).toBeLessThan(TRAIL.NearSpawn)
			t.expect(TRAIL.NearStart).toBeGreaterThan(4)
			-- third person: the camera sits a whole boom (minus the zoom / inspect push-ins) behind the body
			t.expect(TRAIL.NearSpawn).toBeLessThan(CameraConfig.Boom.Kid - 6)
		end)
	end)
end
